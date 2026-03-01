defmodule Prismatic.Registries.CzechRegistryClient do
  @moduledoc """
  Unified client for all Czech registry systems.

  Provides comprehensive access to:
  - ARES (Business Registry)
  - Justice.cz (Commercial Register, Court Records)
  - ISIR (Insolvency Registry)
  - ČÚZK (Property/Land Registry)
  - Additional specialized registries

  This module coordinates searches across all registries and provides
  consolidated due diligence reports.
  """

  require Logger

  alias Prismatic.Registries.AresClient
  alias Prismatic.Registries.JusticeClient
  alias Prismatic.Registries.CuzkClient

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
    results =
      tasks
      |> Task.await_many(60_000)
      |> Enum.zip([:ares, :justice, :isir, :cuzk, :additional])
      |> Enum.into(%{})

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
    Logger.info("Searching for person: #{person_name}")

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

  @doc """
  Get detailed entity report combining all available information.
  """
  @spec get_entity_report(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_entity_report(identifier, type \\ :auto) when is_binary(identifier) do
    Logger.info("Generating entity report for: #{identifier} (type: #{type})")

    case type do
      :business -> get_business_report(identifier)
      :person -> get_person_report(identifier)
      :property -> get_property_report(identifier)
      :auto -> get_auto_report(identifier)
    end
  end

  @doc """
  Check for any legal issues or red flags across all registries.
  """
  @spec check_legal_status(term()) :: term()
  def check_legal_status(identifier) when is_binary(identifier) do
    Logger.info("Checking legal status for: #{identifier}")

    tasks = [
      Task.async(fn -> check_insolvency_status(identifier) end),
      Task.async(fn -> check_court_proceedings(identifier) end),
      Task.async(fn -> check_business_violations(identifier) end),
      Task.async(fn -> check_property_liens(identifier) end)
    ]

    results = Task.await_many(tasks, 30_000)

    risk_assessment = assess_legal_risks(results)

    %{
      insolvency: Enum.at(results, 0),
      court_proceedings: Enum.at(results, 1),
      business_violations: Enum.at(results, 2),
      property_liens: Enum.at(results, 3),
      risk_assessment: risk_assessment
    }
  rescue
    error ->
      Logger.error("Legal status check failed: #{inspect(error)}")
      {:error, {:check_failed, error}}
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
      {:ok, results} -> %{status: :success, data: results, source: :isir}
      {:error, reason} -> %{status: :error, reason: reason, source: :isir}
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

  defp search_insolvency_registry(query) do
    url = "https://isir.justice.cz/isir/public/search.do"

    params = %{
      "nazev" => query,
      "druhRizeni" => "",
      "typHledani" => "obsahuje"
    }

    case make_isir_request(url, params) do
      {:ok, html} -> parse_isir_results(html)
      {:error, reason} -> {:error, reason}
    end
  end

  defp make_isir_request(url, params) do
    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research)"},
        {"Accept-Language", "cs,en;q=0.9"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 2
    ]

    case Req.get(options) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status}} ->
        Logger.error("ISIR registry error: status=#{status}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("ISIR registry request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}
    end
  end

  defp parse_isir_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_isir_entries(document)
        {:ok, results}

      {:error, reason} ->
        Logger.error("Failed to parse ISIR HTML: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_isir_entries(document) do
    document
    |> Floki.find("table.result tr, div.insolvency-item")
    # Skip header
    |> Enum.drop(1)
    |> Enum.map(&parse_isir_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_isir_entry(row) do
    case Floki.find(row, "td") do
      [case_cell, debtor_cell, status_cell, court_cell | _] ->
        %{
          case_number: extract_text(case_cell),
          debtor: extract_text(debtor_cell),
          status: extract_text(status_cell),
          court: extract_text(court_cell),
          detail_url: extract_isir_detail_url(case_cell),
          registry: "ISIR"
        }

      _ ->
        parse_isir_div(row)
    end
  end

  defp parse_isir_div(element) do
    %{
      case_number: extract_isir_case_number(element),
      debtor: extract_isir_debtor(element),
      status: extract_isir_status(element),
      court: extract_isir_court(element),
      detail_url: extract_isir_detail_url(element),
      registry: "ISIR"
    }
  end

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

    case Req.get(options) do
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

    case Req.get(options) do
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

    if title && String.length(String.trim(title)) > 0 do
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

    if title && String.length(String.trim(title)) > 0 do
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

    if title && String.length(String.trim(title)) > 0 do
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

  defp search_person_ares(name) do
    case AresClient.search_by_person(name) do
      {:ok, results} -> results
      {:error, _} -> []
    end
  end

  defp search_person_justice(name) do
    case JusticeClient.search_court_decisions(name) do
      {:ok, results} -> results
      {:error, _} -> []
    end
  end

  defp search_person_isir(name) do
    case search_insolvency_registry(name) do
      {:ok, results} -> results
      {:error, _} -> []
    end
  end

  defp search_person_cuzk(name) do
    case CuzkClient.search_by_owner(name) do
      {:ok, results} -> results
      {:error, _} -> []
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

  # Legal status checks

  defp check_insolvency_status(identifier) do
    case search_insolvency_registry(identifier) do
      {:ok, results} ->
        %{
          has_insolvency: results != [],
          active_cases: filter_active_cases(results),
          total_cases: Enum.count(results)
        }

      {:error, _} ->
        %{has_insolvency: false, active_cases: [], total_cases: 0}
    end
  end

  defp check_court_proceedings(identifier) do
    case JusticeClient.search_court_decisions(identifier) do
      {:ok, results} ->
        %{
          has_proceedings: results != [],
          recent_cases: filter_recent_cases(results),
          total_cases: Enum.count(results)
        }

      {:error, _} ->
        %{has_proceedings: false, recent_cases: [], total_cases: 0}
    end
  end

  defp check_business_violations(_identifier) do
    # Check for business license violations, tax issues, etc.
    # This would require integration with regulatory bodies
    %{
      has_violations: false,
      violations: [],
      last_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_property_liens(identifier) do
    # Check for property liens and encumbrances
    case CuzkClient.search_by_owner(identifier) do
      {:ok, properties} ->
        liens =
          properties
          |> Enum.flat_map(&get_property_liens/1)
          |> Enum.reject(&is_nil/1)

        %{
          has_liens: liens != [],
          liens: liens,
          properties_checked: Enum.count(properties)
        }

      {:error, _} ->
        %{has_liens: false, liens: [], properties_checked: 0}
    end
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

    %{
      search_term: person_name,
      business_connections: ares,
      court_records: justice,
      insolvency_records: isir,
      property_ownership: cuzk,
      risk_indicators: assess_person_risks(results),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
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
      registries_searched: count_searched_registries(results),
      total_matches: count_total_matches(results),
      risk_level: assess_overall_risk(results),
      key_findings: extract_key_findings(results),
      confidence_score: calculate_confidence_score(results),
      search_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Report generation functions

  defp get_business_report(identifier) do
    with {:ok, ares_data} <- AresClient.get_by_ico(identifier),
         {:ok, justice_data} <- JusticeClient.get_commercial_details(identifier) do
      %{
        basic_info: merge_business_info(ares_data, justice_data),
        financial_info: extract_financial_info(ares_data),
        legal_status: check_legal_status(identifier),
        ownership_structure: extract_ownership_structure(justice_data),
        business_activities: extract_business_activities(ares_data),
        compliance_status: assess_compliance_status(ares_data, justice_data),
        report_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp get_person_report(identifier) do
    results = search_person(identifier)

    case results do
      {:ok, data} ->
        %{
          personal_info: extract_personal_info(data),
          business_involvement: data.business_connections,
          legal_history: data.court_records,
          financial_status: data.insolvency_records,
          property_portfolio: data.property_ownership,
          risk_assessment: data.risk_indicators,
          report_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_property_report(identifier) do
    case search_property(identifier) do
      {:ok, property_data} ->
        %{
          property_details: property_data.consolidated_properties,
          ownership_history: get_ownership_history_for_properties(property_data),
          liens_and_encumbrances: get_liens_for_properties(property_data),
          valuation_info: get_valuation_for_properties(property_data),
          legal_restrictions: get_restrictions_for_properties(property_data),
          report_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_auto_report(identifier) do
    # Determine type automatically based on format and search results
    cond do
      looks_like_ico?(identifier) -> get_business_report(identifier)
      looks_like_address?(identifier) -> get_property_report(identifier)
      true -> get_person_report(identifier)
    end
  end

  # Risk assessment functions

  defp assess_legal_risks(results) do
    [insolvency, court_proceedings, business_violations, property_liens] = results

    risk_factors = [
      {insolvency.has_insolvency, :high, "Active insolvency proceedings"},
      {court_proceedings.has_proceedings, :medium, "Court proceedings found"},
      {business_violations.has_violations, :high, "Business violations detected"},
      {property_liens.has_liens, :medium, "Property liens present"}
    ]

    active_risks = Enum.filter(risk_factors, fn {present, _level, _desc} -> present end)

    %{
      overall_risk: calculate_overall_risk_level(active_risks),
      risk_factors: active_risks,
      risk_score: calculate_risk_score(active_risks),
      assessment_date: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp assess_person_risks(results) do
    # Assess risks based on person search results
    %{
      business_risk: assess_business_involvement_risk(Enum.at(results, 0)),
      legal_risk: assess_legal_history_risk(Enum.at(results, 1)),
      financial_risk: assess_financial_status_risk(Enum.at(results, 2)),
      property_risk: assess_property_ownership_risk(Enum.at(results, 3))
    }
  end

  defp assess_overall_risk(results) do
    risk_indicators = [
      has_insolvency_records?(results),
      has_court_proceedings?(results),
      has_business_violations?(results),
      has_property_issues?(results)
    ]

    case Enum.count(risk_indicators, & &1) do
      0 -> :low
      1 -> :medium
      2 -> :medium_high
      _ -> :high
    end
  end

  # Utility functions

  defp extract_text(element) do
    element
    |> Floki.text()
    |> String.trim()
  end

  defp extract_isir_detail_url(element) do
    element
    |> Floki.find("a")
    |> Floki.attribute("href")
    |> List.first()
    |> case do
      nil -> nil
      url -> "https://isir.justice.cz" <> url
    end
  end

  defp extract_isir_case_number(element), do: extract_text(Floki.find(element, ".case-number"))
  defp extract_isir_debtor(element), do: extract_text(Floki.find(element, ".debtor"))
  defp extract_isir_status(element), do: extract_text(Floki.find(element, ".status"))
  defp extract_isir_court(element), do: extract_text(Floki.find(element, ".court"))

  defp extract_potential_ico(query) do
    # Extract potential IČO from query string
    case Regex.run(~r/\b\d{8}\b/, query) do
      [ico] -> ico
      _ -> ""
    end
  end

  defp filter_active_cases(results) do
    Enum.filter(results, fn case_info ->
      case_info.status not in ["uzavřeno", "skončeno", "closed", "terminated"]
    end)
  end

  defp filter_recent_cases(results) do
    # Filter cases from last 5 years
    cutoff_date =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.add(-5 * 365 * 24 * 60 * 60, :second)

    Enum.filter(results, fn case_info ->
      case parse_date(case_info.date) do
        {:ok, parsed_date} ->
          DateTime.compare(parsed_date, cutoff_date) == :gt

        {:error, _} ->
          # If date parsing fails, include in results (safety measure)
          true
      end
    end)
  end

  defp get_property_liens(property) do
    # Get liens for specific property
    case property.detail_url do
      nil -> nil
      url -> fetch_property_liens(url)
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

  defp count_searched_registries(results) do
    Map.keys(results)
    |> Enum.reject(&(&1 == :summary))
    |> Enum.count()
  end

  defp count_total_matches(results) do
    results
    |> Map.values()
    |> Enum.filter(&(is_map(&1) and Map.get(&1, :status) == :success))
    |> Enum.map(&Enum.count(Map.get(&1, :data, [])))
    |> Enum.sum()
  end

  defp extract_key_findings(results) do
    findings = []

    # Check for significant findings in each registry
    findings =
      if has_business_registrations?(results),
        do: ["Business registrations found" | findings],
        else: findings

    findings = if has_court_cases?(results), do: ["Court cases found" | findings], else: findings

    findings =
      if has_insolvency?(results), do: ["Insolvency records found" | findings], else: findings

    findings =
      if has_properties?(results), do: ["Property ownership found" | findings], else: findings

    findings
  end

  defp calculate_confidence_score(results) do
    # Calculate confidence based on successful registry responses
    total_registries = count_searched_registries(results)
    successful_searches = count_successful_searches(results)

    if total_registries > 0 do
      successful_searches / total_registries * 100
    else
      0
    end
  end

  # Helper functions for type detection

  defp looks_like_ico?(identifier) do
    Regex.match?(~r/^\d{8}$/, identifier)
  end

  defp looks_like_address?(identifier) do
    String.contains?(identifier, [",", "ulice", "street", " ", "Brno", "Praha"])
  end

  # Placeholder functions for complex operations

  defp merge_business_info(_ares_data, _justice_data), do: %{}
  defp extract_financial_info(_ares_data), do: %{}
  defp extract_ownership_structure(_justice_data), do: %{}
  defp extract_business_activities(_ares_data), do: %{}
  defp assess_compliance_status(_ares_data, _justice_data), do: %{}
  defp extract_personal_info(_data), do: %{}
  defp get_ownership_history_for_properties(_property_data), do: %{}
  defp get_liens_for_properties(_property_data), do: %{}
  defp get_valuation_for_properties(_property_data), do: %{}
  defp get_restrictions_for_properties(_property_data), do: %{}
  defp calculate_overall_risk_level(_active_risks), do: :medium
  defp calculate_risk_score(_active_risks), do: 5.0
  defp assess_business_involvement_risk(_results), do: :low
  defp assess_legal_history_risk(_results), do: :low
  defp assess_financial_status_risk(_results), do: :low
  defp assess_property_ownership_risk(_results), do: :low
  defp has_insolvency_records?(_results), do: false
  defp has_court_proceedings?(_results), do: false
  defp has_business_violations?(_results), do: false
  defp has_property_issues?(_results), do: false

  defp parse_date(date_string) when is_binary(date_string) do
    # Handle common Czech date formats: "dd.mm.yyyy", "dd/mm/yyyy", "yyyy-mm-dd"
    date_string = String.trim(date_string)

    cond do
      # ISO format: "2024-01-15" or "2024-01-15T10:30:00"
      Regex.match?(~r/^\d{4}-\d{2}-\d{2}/, date_string) ->
        case DateTime.from_iso8601(date_string <> "T00:00:00Z") do
          {:ok, datetime, _} ->
            {:ok, datetime}

          {:error, _} ->
            # Try parsing as date only
            case Date.from_iso8601(date_string) do
              {:ok, date} -> {:ok, DateTime.new!(date, ~T[00:00:00])}
              {:error, reason} -> {:error, reason}
            end
        end

      # Czech format: "15.1.2024" or "15/1/2024"
      Regex.match?(~r/^\d{1,2}[\.\/]\d{1,2}[\.\/]\d{4}$/, date_string) ->
        [day, month, year] = Regex.split(~r/[\.\/]/, date_string)

        with {day_int, ""} <- Integer.parse(day),
             {month_int, ""} <- Integer.parse(month),
             {year_int, ""} <- Integer.parse(year),
             {:ok, date} <- Date.new(year_int, month_int, day_int) do
          {:ok, DateTime.new!(date, ~T[00:00:00])}
        else
          _ -> {:error, :invalid_czech_format}
        end

      # Empty string
      date_string == "" ->
        {:error, :empty_date}

      # Unknown format
      true ->
        {:error, :unknown_format}
    end
  end

  defp parse_date(nil), do: {:error, :nil_date}
  defp parse_date(_), do: {:error, :invalid_type}
  defp fetch_property_liens(_url), do: nil
  defp has_business_registrations?(_results), do: false
  defp has_court_cases?(_results), do: false
  defp has_insolvency?(_results), do: false
  defp has_properties?(_results), do: false
  defp count_successful_searches(_results), do: 0
end
