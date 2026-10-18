defmodule Prismatic.Registries.CzechRegistryClient do
  @moduledoc """
  Unified client for all Czech registry systems.

  Provides comprehensive access to:
  - ARES (Business Registry)
  - Justice.cz (Commercial Register, Court Records)
  - ISIR (Insolvency Registry)
  - ČÚZK (Property/Land Registry)
  - Additional specialized registries

  This module coordinates searches across all registries.

  ## Removed in #2093

    * `get_entity_report/2` and `check_legal_status/1`, with their helpers.
      Their content came from placeholders (`merge_business_info/2 -> %{}`,
      `calculate_overall_risk_level/1 -> :medium`, `calculate_risk_score/1 ->
      5.0`, `check_business_violations/1` and others).
    * `summary.risk_level` of `comprehensive_search/1`: computed from four
      functions that returned `false`, so it was `:low` for every query.
    * `summary.confidence_score`: `count_successful_searches/1` returned `0`,
      so it was `0.0` for every query.
    * `:risk_indicators` of `search_person/1`: four functions returning `:low`.

  The summary now carries `:registries_answered` and `:registries_failed`
  instead; no risk level is stated because nothing computes one.

  ## Changed in #2094

    * `search_person/1` asks ISIR for the person with the first name and the
      surname in their own form fields
      (`JusticeClient.search_person_insolvency_page/1`). The whole name used to
      go into the surname field, which matches nobody, so every person lookup
      answered a stated zero for a query ISIR was never asked.
    * ISIR returns at most 50 debtors per request. `search_person/1` adds
      `:insolvency_stated_count` and `:insolvency_truncated` (both `nil` when
      ISIR could not be read), and the `:isir` entry of
      `comprehensive_search/1` carries `:stated_count` and `:truncated` when it
      succeeded, so a list ISIR cut off is not read as complete.

  Caller audit (2026-10-08). `git grep -E` does not honour `\\b` — a pattern
  written with it matches nothing and reads as "no reader" — so use `-w`:

      git grep -nwE 'get_entity_report|check_legal_status' -- .
      git grep -nwE 'risk_indicators' -- apps e2e-playwright ':!apps/prismatic/test'

  The first finds only an unrelated private `check_legal_status/1` in
  `prismatic_cer/vetting.ex`. The second has many hits, all of them other
  modules' own `risk_indicators` data; none is fed by `search_person/1`. This
  module's results are read by `prismatic_web/…/live/czech_registries_live.ex`
  (`summary.registries_searched`, `summary.total_matches`),
  `prismatic/investigations/person_investigation.ex` (the `search_person/1`
  result as a whole) and `mix prismatic.registry.search`; what they read is
  pinned in `test/prismatic/registries/consumer_contract_test.exs`.
  """

  require Logger

  @main_registries [:ares, :justice, :isir, :cuzk]

  alias Prismatic.Registries.AresClient
  alias Prismatic.Registries.CuzkClient
  alias Prismatic.Registries.JusticeClient
  alias Prismatic.Registries.ReqOptions

  @doc """
  Perform comprehensive due diligence search across all Czech registries.

  ## Examples

      iex> CzechRegistryClient.comprehensive_search("Martin Pavlik")
      {:ok, %{
        ares: [...],
        justice: [...],
        isir: [...],
        cuzk: [...],
        summary: %{...}
      }}
  """
  @spec comprehensive_search(term()) :: term()
  def comprehensive_search(query) when is_binary(query) do
    Logger.info("Starting comprehensive Czech registry search for: #{query}")

    # Run searches in parallel across all registries
    tasks = [
      Task.async(fn -> search_ares(query) end),
      Task.async(fn -> search_justice(query) end),
      Task.async(fn -> search_isir(query) end),
      Task.async(fn -> search_cuzk(query) end),
      Task.async(fn -> search_additional_registries(query) end)
    ]

    # Collect results with timeout
    # Keys first: `Enum.zip(results, keys)` built a map keyed by the result
    # maps, so `results[:ares]` was nil for every registry and the summary
    # always reported zero matches.
    results =
      [:ares, :justice, :isir, :cuzk, :additional]
      |> Enum.zip(Task.await_many(tasks, 60_000))
      |> Map.new()

    # Generate consolidated summary
    summary = generate_summary(results, query)

    final_results = Map.put(results, :summary, summary)

    {:ok, final_results}
  rescue
    error ->
      Logger.error("Comprehensive search failed: #{inspect(error)}")
      {:error, {:search_failed, error}}
  end

  @doc """
  Search specifically for business entities.
  """
  @spec search_business(term()) :: term()
  def search_business(business_name) when is_binary(business_name) do
    Logger.info("Searching for business: #{business_name}")

    with {:ok, ares_results} <- AresClient.search_by_name(business_name),
         {:ok, justice_results} <- JusticeClient.search_commercial_register(business_name) do
      consolidated = consolidate_business_results(ares_results, justice_results, business_name)
      {:ok, consolidated}
    else
      {:error, reason} ->
        Logger.error("Business search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Search specifically for individuals.
  """
  @spec search_person(term()) :: term()
  def search_person(person_name) when is_binary(person_name) do
    # The person's name is personal data and is not logged.
    Logger.debug("Searching for person")

    tasks = [
      Task.async(fn -> search_person_ares(person_name) end),
      Task.async(fn -> search_person_justice(person_name) end),
      Task.async(fn -> search_person_isir(person_name) end),
      Task.async(fn -> search_person_cuzk(person_name) end)
    ]

    results = Task.await_many(tasks, 45_000)

    consolidated = consolidate_person_results(results, person_name)
    {:ok, consolidated}
  rescue
    error ->
      Logger.error("Person search failed: #{inspect(error)}")
      {:error, {:search_failed, error}}
  end

  @doc """
  Search property records.
  """
  @spec search_property(term()) :: term()
  def search_property(address_or_owner) when is_binary(address_or_owner) do
    Logger.info("Searching property records for: #{address_or_owner}")

    # Try both address and owner searches
    with {:ok, by_address} <- search_property_by_address(address_or_owner),
         {:ok, by_owner} <- search_property_by_owner(address_or_owner) do
      consolidated = consolidate_property_results(by_address, by_owner)
      {:ok, consolidated}
    else
      {:error, reason} ->
        Logger.error("Property search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Private functions for individual registry searches

  defp search_ares(query) do
    case AresClient.search_by_name(query) do
      {:ok, results} -> %{status: :success, data: results, source: :ares}
      {:error, reason} -> %{status: :error, reason: reason, source: :ares}
    end
  end

  defp search_justice(query) do
    case JusticeClient.search_commercial_register(query) do
      {:ok, results} -> %{status: :success, data: results, source: :justice}
      {:error, reason} -> %{status: :error, reason: reason, source: :justice}
    end
  end

  defp search_isir(query) do
    case search_insolvency_registry(query) do
      {:ok, page} ->
        %{
          status: :success,
          data: page.entries,
          stated_count: page.stated_count,
          truncated: page.truncated,
          source: :isir
        }

      {:error, reason} ->
        %{status: :error, reason: reason, source: :isir}
    end
  end

  defp search_cuzk(query) do
    case CuzkClient.search_by_owner(query) do
      {:ok, results} -> %{status: :success, data: results, source: :cuzk}
      {:error, reason} -> %{status: :error, reason: reason, source: :cuzk}
    end
  end

  defp search_additional_registries(query) do
    # Search additional specialized registries
    results = %{}

    # VAT Registry
    vat_results = search_vat_registry(query)
    results = Map.put(results, :vat, vat_results)

    # Professional Registers (lawyers, doctors, etc.)
    professional_results = search_professional_registers(query)
    results = Map.put(results, :professional, professional_results)

    # Municipal Registers
    municipal_results = search_municipal_registers(query)
    results = Map.put(results, :municipal, municipal_results)

    %{status: :success, data: results, source: :additional}
  end

  # ISIR (Insolvency Registry) Implementation
  #
  # Delegates to JusticeClient.search_insolvency_page/1 instead of duplicating a
  # second, independently-broken ISIR client here. Historically this module
  # had its own copy hitting "https://isir.justice.cz/isir/public/search.do"
  # (a 500 on the real server) while JusticeClient hit a different, also-wrong
  # "https://isir.justice.cz/public/search.do" (a 404) -- two divergent wrong
  # URLs for the same lookup. JusticeClient now hits the
  # real, verified ISIR search endpoint
  # (https://isir.justice.cz/isir/ueu/vysledek_lustrace.do), so this module
  # reuses that single implementation. The page form, not the bare list, so
  # the callers can say when ISIR found more debtors than it returned.
  defp search_insolvency_registry(query) do
    query |> JusticeClient.search_insolvency_page() |> tag_isir_entries()
  end

  defp tag_isir_entries({:ok, page}) do
    {:ok, %{page | entries: Enum.map(page.entries, &Map.put(&1, :registry, "ISIR"))}}
  end

  defp tag_isir_entries({:error, reason}), do: {:error, reason}

  # Additional registry search implementations

  defp search_vat_registry(query) do
    # Search VAT registry for tax identification
    case AresClient.get_vat_info("CZ" <> extract_potential_ico(query)) do
      {:ok, vat_info} -> %{status: :success, data: vat_info}
      {:error, _} -> %{status: :not_found, data: []}
    end
  end

  defp search_professional_registers(query) do
    # Search professional registers (lawyers, doctors, architects, etc.)
    results = %{}

    # Czech Bar Association (lawyers)
    lawyer_results = search_czech_bar_association(query)
    results = Map.put(results, :lawyers, lawyer_results)

    # Czech Medical Association (doctors)
    doctor_results = search_czech_medical_association(query)
    results = Map.put(results, :doctors, doctor_results)

    # Czech Chamber of Architects
    architect_results = search_architect_chamber(query)
    results = Map.put(results, :architects, architect_results)

    # Czech Chamber of Engineers and Technicians
    engineer_results = search_engineer_chamber(query)
    results = Map.put(results, :engineers, engineer_results)

    %{status: :success, data: results}
  end

  defp search_czech_bar_association(query) do
    # Czech Bar Association - https://www.cak.cz
    url = "https://www.cak.cz/scripts/detail.php"

    case search_professional_registry(url, query, :lawyers) do
      {:ok, results} -> %{status: :success, data: results, registry: "Czech Bar Association"}
      {:error, _} -> %{status: :not_found, data: [], registry: "Czech Bar Association"}
    end
  end

  defp search_czech_medical_association(query) do
    # Czech Medical Association - https://www.lkcr.cz
    case search_professional_registry("https://www.lkcr.cz", query, :doctors) do
      {:ok, results} -> %{status: :success, data: results, registry: "Czech Medical Association"}
      {:error, _} -> %{status: :not_found, data: [], registry: "Czech Medical Association"}
    end
  end

  defp search_architect_chamber(query) do
    # Czech Chamber of Architects - https://www.cka.cz
    case search_professional_registry("https://www.cka.cz", query, :architects) do
      {:ok, results} ->
        %{status: :success, data: results, registry: "Czech Chamber of Architects"}

      {:error, _} ->
        %{status: :not_found, data: [], registry: "Czech Chamber of Architects"}
    end
  end

  defp search_engineer_chamber(query) do
    # Czech Chamber of Engineers - https://www.ckait.cz
    case search_professional_registry("https://www.ckait.cz", query, :engineers) do
      {:ok, results} -> %{status: :success, data: results, registry: "Czech Chamber of Engineers"}
      {:error, _} -> %{status: :not_found, data: [], registry: "Czech Chamber of Engineers"}
    end
  end

  defp search_professional_registry(base_url, query, profession_type) do
    # Generic professional registry search
    search_params = %{
      "name" => query,
      "surname" => extract_surname(query),
      "action" => "search"
    }

    options = [
      url: "#{base_url}/search",
      params: search_params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml"},
        {"User-Agent",
         "Mozilla/5.0 (compatible; PrismaticWeb/1.0; Professional Registry Search)"},
        {"Accept-Language", "cs,en;q=0.9"}
      ],
      receive_timeout: 15_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 2
    ]

    case Req.get(ReqOptions.merge(options)) do
      {:ok, %{status: 200, body: body}} ->
        parse_professional_registry_results(body, profession_type)

      {:ok, %{status: status}} ->
        Logger.warning("Professional registry search failed: #{base_url}, status=#{status}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.warning(
          "Professional registry request failed: #{base_url}, reason=#{inspect(reason)}"
        )

        {:error, {:request_failed, reason}}
    end
  rescue
    error ->
      Logger.warning("Professional registry search error: #{inspect(error)}")
      {:error, {:search_error, error}}
  end

  defp parse_professional_registry_results(html, profession_type) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_professional_entries(document, profession_type)
        {:ok, results}

      {:error, reason} ->
        Logger.warning("Failed to parse professional registry HTML: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_professional_entries(document, profession_type) do
    case profession_type do
      :lawyers ->
        document
        |> Floki.find(".lawyer-record, .attorney-record, tr.result-row")
        |> Enum.map(&parse_lawyer_entry/1)
        |> Enum.reject(&is_nil/1)

      :doctors ->
        document
        |> Floki.find(".doctor-record, .physician-record, tr.result-row")
        |> Enum.map(&parse_doctor_entry/1)
        |> Enum.reject(&is_nil/1)

      :architects ->
        document
        |> Floki.find(".architect-record, tr.result-row")
        |> Enum.map(&parse_architect_entry/1)
        |> Enum.reject(&is_nil/1)

      :engineers ->
        document
        |> Floki.find(".engineer-record, tr.result-row")
        |> Enum.map(&parse_engineer_entry/1)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end

  defp parse_lawyer_entry(element) do
    %{
      name: extract_text_safe(Floki.find(element, ".name, .lawyer-name, td:nth-child(1)")),
      registration_number: extract_text_safe(Floki.find(element, ".reg-number, td:nth-child(2)")),
      specialization: extract_text_safe(Floki.find(element, ".specialization, td:nth-child(3)")),
      office_address: extract_text_safe(Floki.find(element, ".address, td:nth-child(4)")),
      status: extract_text_safe(Floki.find(element, ".status, td:nth-child(5)")) || "active",
      profession: "lawyer",
      registry: "Czech Bar Association"
    }
  end

  defp parse_doctor_entry(element) do
    %{
      name: extract_text_safe(Floki.find(element, ".name, .doctor-name, td:nth-child(1)")),
      registration_number: extract_text_safe(Floki.find(element, ".reg-number, td:nth-child(2)")),
      specialization: extract_text_safe(Floki.find(element, ".specialization, td:nth-child(3)")),
      workplace: extract_text_safe(Floki.find(element, ".workplace, td:nth-child(4)")),
      status: extract_text_safe(Floki.find(element, ".status, td:nth-child(5)")) || "active",
      profession: "doctor",
      registry: "Czech Medical Association"
    }
  end

  defp parse_architect_entry(element) do
    %{
      name: extract_text_safe(Floki.find(element, ".name, .architect-name, td:nth-child(1)")),
      registration_number: extract_text_safe(Floki.find(element, ".reg-number, td:nth-child(2)")),
      authorization: extract_text_safe(Floki.find(element, ".authorization, td:nth-child(3)")),
      office_address: extract_text_safe(Floki.find(element, ".address, td:nth-child(4)")),
      status: extract_text_safe(Floki.find(element, ".status, td:nth-child(5)")) || "active",
      profession: "architect",
      registry: "Czech Chamber of Architects"
    }
  end

  defp parse_engineer_entry(element) do
    %{
      name: extract_text_safe(Floki.find(element, ".name, .engineer-name, td:nth-child(1)")),
      registration_number: extract_text_safe(Floki.find(element, ".reg-number, td:nth-child(2)")),
      field: extract_text_safe(Floki.find(element, ".field, td:nth-child(3)")),
      authorization: extract_text_safe(Floki.find(element, ".authorization, td:nth-child(4)")),
      status: extract_text_safe(Floki.find(element, ".status, td:nth-child(5)")) || "active",
      profession: "engineer",
      registry: "Czech Chamber of Engineers"
    }
  end

  defp extract_text_safe(elements) when is_list(elements) do
    case elements do
      [element | _] -> extract_text(element)
      [] -> nil
    end
  end

  defp extract_text_safe(element) when is_tuple(element) do
    extract_text(element)
  end

  defp extract_text_safe(_), do: nil

  defp extract_surname(full_name) do
    # Extract surname (last word) from full name for professional registry searches
    full_name
    |> String.split()
    |> List.last()
    |> case do
      nil -> ""
      surname -> String.trim(surname)
    end
  end

  defp search_municipal_registers(query) do
    # Search municipal business registers and local permits
    # Major Czech cities municipal registers
    cities = [
      {"Praha", "https://www.praha.eu/"},
      {"Brno", "https://www.brno.cz/"},
      {"Ostrava", "https://www.ostrava.cz/"},
      {"Plzen", "https://www.plzen.eu/"},
      {"Liberec", "https://www.liberec.cz/"},
      {"Olomouc", "https://www.olomouc.eu/"},
      {"Ceske Budejovice", "https://www.c-budejovice.cz/"},
      {"Hradec Kralove", "https://www.hradeckralove.org/"}
    ]

    # Search each major city's municipal records
    city_results =
      cities
      |> Enum.map(fn {city_name, base_url} ->
        Task.async(fn -> search_city_municipal_records(city_name, base_url, query) end)
      end)
      |> Task.await_many(30_000)
      |> Enum.zip(cities)
      |> Enum.into(%{}, fn {result, {city_name, _url}} ->
        {String.downcase(city_name), result}
      end)

    %{status: :success, data: city_results}
  rescue
    error ->
      Logger.warning("Municipal registers search failed: #{inspect(error)}")
      %{status: :error, data: [], error: inspect(error)}
  end

  defp search_city_municipal_records(city_name, base_url, query) do
    # Search municipal business registers and permits for specific city
    search_endpoints = [
      # Business register
      "/podnikani/registr",
      # Permits list
      "/povoleni/seznam",
      # Official announcements
      "/uredni-deska",
      # General search
      "/search"
    ]

    results =
      search_endpoints
      |> Enum.map(fn endpoint ->
        search_municipal_endpoint("#{base_url}#{endpoint}", query, city_name)
      end)
      |> Enum.reject(&is_nil/1)
      |> List.flatten()

    %{
      city: city_name,
      results: results,
      count: Enum.count(results),
      searched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  rescue
    error ->
      Logger.debug("Municipal search failed for #{city_name}: #{inspect(error)}")
      %{city: city_name, results: [], count: 0, error: inspect(error)}
  end

  defp search_municipal_endpoint(url, query, city_name) do
    search_params = %{
      "q" => query,
      "search" => query,
      "query" => query,
      "nazev" => query
    }

    options = [
      url: url,
      params: search_params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; Municipal Registry Search)"},
        {"Accept-Language", "cs,en;q=0.9"}
      ],
      receive_timeout: 10_000,
      retry: :safe_transient,
      retry_log_level: :debug,
      max_retries: 1
    ]

    case Req.get(ReqOptions.merge(options)) do
      {:ok, %{status: 200, body: body}} ->
        parse_municipal_results(body, city_name)

      {:ok, %{status: status}} when status in 400..499 ->
        # Client errors - don't retry, log as debug
        Logger.debug("Municipal endpoint not found: #{url} (status: #{status})")
        []

      {:ok, %{status: status}} ->
        # Server errors
        Logger.debug("Municipal endpoint error: #{url} (status: #{status})")
        []

      {:error, reason} ->
        Logger.debug("Municipal endpoint request failed: #{url}, reason: #{inspect(reason)}")
        []
    end
  rescue
    error ->
      Logger.debug("Municipal endpoint search error: #{url}, error: #{inspect(error)}")
      []
  end

  defp parse_municipal_results(html, city_name) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        extract_municipal_entries(document, city_name)

      {:error, reason} ->
        Logger.debug("Failed to parse municipal HTML for #{city_name}: #{inspect(reason)}")
        []
    end
  end

  defp extract_municipal_entries(document, city_name) do
    # Extract various types of municipal records
    results = []

    # Business licenses and permits
    business_entries =
      document
      |> Floki.find(".business-license, .permit-record, .license-entry, tr.result-row")
      |> Enum.map(&parse_municipal_business_entry(&1, city_name))
      |> Enum.reject(&is_nil/1)

    results = results ++ business_entries

    # Official announcements and notices
    announcement_entries =
      document
      |> Floki.find(".announcement, .notice, .official-board-item")
      |> Enum.map(&parse_municipal_announcement(&1, city_name))
      |> Enum.reject(&is_nil/1)

    results = results ++ announcement_entries

    # General search results
    general_entries =
      document
      |> Floki.find(".search-result, .result-item")
      |> Enum.map(&parse_municipal_general_entry(&1, city_name))
      |> Enum.reject(&is_nil/1)

    results ++ general_entries
  end

  defp parse_municipal_business_entry(element, city_name) do
    title = extract_text_safe(Floki.find(element, ".title, .name, td:nth-child(1), h3, h4"))

    business_name =
      extract_text_safe(Floki.find(element, ".business-name, .company, td:nth-child(2)"))

    permit_type =
      extract_text_safe(Floki.find(element, ".permit-type, .license-type, td:nth-child(3)"))

    valid_until = extract_text_safe(Floki.find(element, ".valid-until, .expiry, td:nth-child(4)"))

    if title && String.trim(title) != "" do
      %{
        type: "municipal_business_license",
        title: title,
        business_name: business_name || title,
        permit_type: permit_type || "business_permit",
        valid_until: valid_until,
        city: city_name,
        source: "municipal_registry"
      }
    else
      nil
    end
  end

  defp parse_municipal_announcement(element, city_name) do
    title = extract_text_safe(Floki.find(element, ".title, .subject, h3, h4"))
    date = extract_text_safe(Floki.find(element, ".date, .published"))
    content_preview = extract_text_safe(Floki.find(element, ".content, .description, .preview"))

    if title && String.trim(title) != "" do
      %{
        type: "municipal_announcement",
        title: title,
        date: date,
        content_preview: content_preview,
        city: city_name,
        source: "municipal_official_board"
      }
    else
      nil
    end
  end

  defp parse_municipal_general_entry(element, city_name) do
    title = extract_text_safe(Floki.find(element, ".title, h3, h4, a"))
    description = extract_text_safe(Floki.find(element, ".description, .content, p"))
    link = Floki.find(element, "a") |> Floki.attribute("href") |> List.first()

    if title && String.trim(title) != "" do
      %{
        type: "municipal_general_record",
        title: title,
        description: description,
        link: link,
        city: city_name,
        source: "municipal_website"
      }
    else
      nil
    end
  end

  # Person-specific searches

  # NOTE: these return {:ok, results} | {:error, source, reason} (rather than
  # silently collapsing an error into an empty list) so that
  # consolidate_person_results/2 can tell "we checked and found nothing"
  # apart from "the underlying registry call failed" -- see the `errors` /
  # `sources_failed` fields on the consolidated result.
  defp search_person_ares(name) do
    case AresClient.search_by_person(name) do
      {:ok, results} -> {:ok, results}
      {:error, reason} -> {:error, :ares, reason}
    end
  end

  defp search_person_justice(name) do
    case JusticeClient.search_court_decisions(name) do
      {:ok, results} -> {:ok, results}
      {:error, reason} -> {:error, :justice, reason}
    end
  end

  # A person is looked up by first name and surname in their own ISIR fields;
  # search_insolvency_registry/1 would put the whole name in the surname field.
  defp search_person_isir(name) do
    case name |> JusticeClient.search_person_insolvency_page() |> tag_isir_entries() do
      {:ok, page} -> {:ok, page}
      {:error, reason} -> {:error, :isir, reason}
    end
  end

  defp search_person_cuzk(name) do
    case CuzkClient.search_by_owner(name) do
      {:ok, results} -> {:ok, results}
      {:error, reason} -> {:error, :cuzk, reason}
    end
  end

  # Property-specific searches

  defp search_property_by_address(address) do
    parts = String.split(address, [",", " "], trim: true)

    case parts do
      [street | rest] ->
        city = Enum.find(rest, &(String.length(&1) > 2))
        CuzkClient.search_by_address(street, city || "Brno")

      _ ->
        {:error, :invalid_address}
    end
  end

  defp search_property_by_owner(owner) do
    CuzkClient.search_by_owner(owner)
  end

  # Consolidation and reporting functions

  defp consolidate_business_results(ares_results, justice_results, business_name) do
    %{
      search_term: business_name,
      ares_matches: ares_results,
      justice_matches: justice_results,
      consolidated_entities: merge_business_entities(ares_results, justice_results),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp consolidate_person_results(results, person_name) do
    [ares, justice, isir, cuzk] = results

    {business_connections, ares_error} = unwrap_person_search_result(ares)
    {court_records, justice_error} = unwrap_person_search_result(justice)
    {isir_page, isir_error} = unwrap_isir_page(isir)
    {property_ownership, cuzk_error} = unwrap_person_search_result(cuzk)

    errors = Enum.reject([ares_error, justice_error, isir_error, cuzk_error], &is_nil/1)

    %{
      search_term: person_name,
      business_connections: business_connections,
      court_records: court_records,
      insolvency_records: isir_page.entries,
      # How many debtors ISIR stated and whether `insolvency_records` holds
      # only the first page of them; both nil when ISIR could not be read.
      insolvency_stated_count: isir_page.stated_count,
      insolvency_truncated: isir_page.truncated,
      property_ownership: property_ownership,
      # Explicit failure surfacing: an empty list above means "checked, no
      # matches" ONLY when the corresponding source is absent from `errors`.
      # If a source appears here, that field is empty because the lookup
      # itself failed, not because nothing was found -- callers must not
      # treat an errored source as a clean negative result.
      errors: errors,
      sources_failed: Enum.map(errors, & &1.source),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp unwrap_person_search_result({:ok, results}), do: {results, nil}

  defp unwrap_person_search_result({:error, source, reason}) do
    {[], %{source: source, reason: reason}}
  end

  defp unwrap_isir_page({:ok, page}), do: {page, nil}

  defp unwrap_isir_page({:error, source, reason}) do
    {%{entries: [], stated_count: nil, truncated: nil}, %{source: source, reason: reason}}
  end

  defp consolidate_property_results(by_address, by_owner) do
    %{
      address_search: by_address,
      owner_search: by_owner,
      consolidated_properties: merge_property_results(by_address, by_owner),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp generate_summary(results, query) do
    %{
      search_query: query,
      registries_searched: length(@main_registries),
      # Which registries answered and which did not. No risk level is
      # stated: nothing in this module computes one.
      registries_answered: registries_with_status(results, :success),
      registries_failed: registries_with_status(results, :error),
      total_matches: count_total_matches(results),
      key_findings: extract_key_findings(results),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Utility functions

  defp extract_text(element) do
    element
    |> Floki.text()
    |> String.trim()
  end

  defp extract_potential_ico(query) do
    # Extract potential IČO from query string
    case Regex.run(~r/\b\d{8}\b/, query) do
      [ico] -> ico
      _ -> ""
    end
  end

  defp merge_business_entities(ares_results, justice_results) do
    # Merge business entities from different sources by IČO
    ares_by_ico = Map.new(ares_results, fn entity -> {entity.ico, entity} end)

    Enum.map(justice_results, fn justice_entity ->
      case Map.get(ares_by_ico, justice_entity.ico) do
        nil -> %{source: :justice_only, data: justice_entity}
        ares_entity -> %{source: :both, ares: ares_entity, justice: justice_entity}
      end
    end)
  end

  defp merge_property_results(by_address, by_owner) do
    # Merge property results, avoiding duplicates
    by_address_ids = MapSet.new(by_address, & &1.parcel_number)

    additional_from_owner =
      by_owner
      |> Enum.reject(fn prop -> MapSet.member?(by_address_ids, prop.parcel_number) end)

    by_address ++ additional_from_owner
  end

  defp registries_with_status(results, status) do
    for registry <- @main_registries,
        match?(%{status: ^status}, Map.get(results, registry)),
        do: registry
  end

  # Matches in the four main registries. The `:additional` bundle carries a
  # map of sub-lookups, not a list of matches, and is not counted.
  defp count_total_matches(results) do
    for registry <- @main_registries,
        %{status: :success, data: data} when is_list(data) <- [Map.get(results, registry)],
        reduce: 0 do
      total -> total + length(data)
    end
  end

  # One line per registry that answered with at least one match.
  defp extract_key_findings(results) do
    labels = [
      ares: "Business registrations found in ARES",
      justice: "Subjects found in the public register",
      isir: "Insolvency records found",
      cuzk: "Property ownership found"
    ]

    for {registry, label} <- labels,
        %{status: :success, data: [_ | _] = data} <- [Map.get(results, registry)] do
      "#{label} (#{length(data)})"
    end
  end
end
