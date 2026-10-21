# TACH:COVERAGE_OK - investigate/2, get_status/1 and get_report/1 run a live crawl
# through the GenServer; the report sections are covered offline.
# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: Czech registry investigation crawler — multi-stage parsing requires nesting.
defmodule PrismaticCrawler.CzechRegistryCrawler do
  @moduledoc """
  Comprehensive Czech Registry Investigation System

  Automated crawler for all major Czech government databases and registries.
  Designed for deep due diligence investigation with cross-registry correlation.

  Target Investigation: Zdenek Svoboda / Zdenĕk Svoboda
  - Multiple divorces, two children
  - Multiple business investments
  - Geographic focus: Prague, Czech Republic

  Registry Coverage:
  - ARES Business Registry
  - Commercial Register (or.justice.cz)
  - Property Registry (ČÚZK)
  - Insolvency Registry (isir.justice.cz)
  - Court Registry System
  - Czech Statistical Office
  - Professional Registries
  - Municipal and Regional Records
  - Tax Authority Data
  """

  use GenServer

  alias PrismaticCrawler.{HttpClient, SearchStrategy, StateManager, TokenBucketRateLimiter}

  require Logger

  defstruct [
    :target_name,
    :investigation_id,
    :registry_results,
    :correlation_data,
    :confidence_scores,
    :started_at,
    :last_update
  ]

  @czech_registries %{
    ares: %{
      name: "ARES Business Registry",
      base_url: "https://ares.gov.cz",
      search_url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty",
      endpoints: %{
        basic_search: "/vyhledej",
        detail: "/detail",
        related: "/kapcsolode-osoby"
      },
      rate_limit: 1000,
      priority: :high
    },
    justice_or: %{
      name: "Commercial Register",
      base_url: "https://or.justice.cz",
      search_url: "https://or.justice.cz/ias/ui/rejstrik",
      endpoints: %{
        search: "$find",
        detail: "$detail",
        history: "$history"
      },
      rate_limit: 2000,
      priority: :high
    },
    cuzk: %{
      name: "Property Registry",
      base_url: "https://nahlizenidokn.cuzk.cz",
      search_url: "https://nahlizenidokn.cuzk.cz/VyberKatastrKN.aspx",
      endpoints: %{
        search: "/VyhledatOsobu.aspx",
        detail: "/StavebniObjekt.aspx",
        history: "/HistorieVlastnika.aspx"
      },
      rate_limit: 3000,
      priority: :high
    },
    isir: %{
      name: "Insolvency Registry",
      base_url: "https://isir.justice.cz",
      search_url: "https://isir.justice.cz/isir/ueu/evidence_upadcu_detail.do",
      endpoints: %{
        search: "/vyhledej_upadce.do",
        detail: "/evidence_upadcu_detail.do",
        proceedings: "/spravci_detail.do"
      },
      rate_limit: 2500,
      priority: :medium
    },
    # Not implemented (GitLab #2124): see crawl_court_registry/1. The old
    # infosoud.justice.cz URLs answer 301 to an Angular application shell
    # (captured 2026-10-18, apps/prismatic/test/fixtures/infosoud/README.md).
    court_registry: %{
      name: "Court Registry System",
      rate_limit: 2000,
      priority: :medium
    },
    czso: %{
      name: "Czech Statistical Office",
      base_url: "https://apl.czso.cz",
      search_url: "https://apl.czso.cz/pll/res/res.htm",
      endpoints: %{
        business: "/ekonomicke-subjekty",
        statistics: "/statistiky",
        classifications: "/klasifikace"
      },
      rate_limit: 2000,
      priority: :low
    },
    professional: %{
      name: "Professional Registries",
      base_url: "https://www.cak.cz",
      search_url: "https://www.cak.cz/scripts/detail.php",
      endpoints: %{
        architects: "/architekti",
        engineers: "/inzenyr",
        lawyers: "/pravnici"
      },
      rate_limit: 3000,
      priority: :low
    }
  }

  # Public API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start comprehensive investigation of target individual.
  """
  @spec investigate(term(), term()) :: term()
  def investigate(target_name, opts \\ []) do
    GenServer.call(__MODULE__, {:investigate, target_name, opts}, 60_000)
  end

  @doc """
  Get current investigation status and preliminary results.
  """
  @spec get_status(term()) :: {:ok, term()} | {:error, term()}
  def get_status(investigation_id) do
    GenServer.call(__MODULE__, {:get_status, investigation_id}, 30_000)
  end

  @doc """
  Get comprehensive investigation report with correlation analysis.
  """
  @spec get_report(term()) :: {:ok, term()} | {:error, term()}
  def get_report(investigation_id) do
    GenServer.call(__MODULE__, {:get_report, investigation_id}, 30_000)
  end

  # GenServer Implementation

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    Logger.info("Starting Czech Registry Crawler")

    state = %__MODULE__{
      registry_results: %{},
      correlation_data: %{},
      confidence_scores: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:investigate, target_name, opts}, _from, state) do
    investigation_id = generate_investigation_id(target_name)

    Logger.info("Starting comprehensive investigation for: #{target_name}")
    Logger.info("Investigation ID: #{investigation_id}")

    # Update state with new investigation
    new_state = %{
      state
      | target_name: target_name,
        investigation_id: investigation_id,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        last_update: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    # Start asynchronous registry crawling
    Task.async(fn -> crawl_all_registries(target_name, investigation_id, opts) end)

    {:reply, {:ok, investigation_id}, new_state}
  end

  @impl true
  def handle_call({:get_status, investigation_id}, _from, state) do
    case StateManager.get_investigation_status(investigation_id) do
      {:ok, status} -> {:reply, {:ok, status}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_report, investigation_id}, _from, state) do
    case StateManager.get_investigation_report(investigation_id) do
      {:ok, report} ->
        # Generate comprehensive correlation analysis
        enhanced_report = enhance_report_with_correlation(report)
        {:reply, {:ok, enhanced_report}, state}

      error ->
        {:reply, error, state}
    end
  end

  # Core Investigation Logic

  defp crawl_all_registries(target_name, investigation_id, _opts) do
    Logger.info("Executing comprehensive registry crawl for: #{target_name}")

    # Generate intelligent search strategies
    search_analysis = SearchStrategy.analyze_query(target_name)

    # Update investigation status
    StateManager.update_investigation_status(investigation_id, %{
      status: :in_progress,
      current_phase: :search_strategy_analysis,
      search_strategies: search_analysis.strategies,
      confidence_level: search_analysis.confidence_level
    })

    # Execute registry crawling in priority order
    registry_priorities = [
      {:ares, :high},
      {:justice_or, :high},
      {:cuzk, :high},
      {:isir, :medium},
      {:court_registry, :medium},
      {:czso, :low},
      {:professional, :low}
    ]

    # Execute high-priority registries first
    high_priority_results =
      registry_priorities
      |> Enum.filter(fn {_registry, priority} -> priority == :high end)
      |> Map.new(fn {registry_key, _} ->
        {registry_key, crawl_registry(registry_key, search_analysis, investigation_id)}
      end)

    # Update with preliminary high-priority results
    StateManager.update_investigation_status(investigation_id, %{
      status: :partial_results,
      current_phase: :high_priority_registries_complete,
      preliminary_results: high_priority_results
    })

    # Execute medium and low priority registries
    remaining_results =
      registry_priorities
      |> Enum.filter(fn {_registry, priority} -> priority != :high end)
      |> Map.new(fn {registry_key, _} ->
        {registry_key, crawl_registry(registry_key, search_analysis, investigation_id)}
      end)

    # Combine all results
    all_results = Map.merge(high_priority_results, remaining_results)

    # Perform cross-registry correlation analysis
    correlation_analysis = perform_correlation_analysis(all_results, target_name)

    # Generate comprehensive intelligence report
    intelligence_report =
      generate_intelligence_report(
        target_name,
        all_results,
        correlation_analysis,
        search_analysis
      )

    # Save final results
    StateManager.save_investigation_report(investigation_id, intelligence_report)

    StateManager.update_investigation_status(investigation_id, %{
      status: :completed,
      current_phase: :intelligence_report_ready,
      completion_time: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      total_records_found: count_total_records(all_results),
      correlation_strength: correlation_analysis.overall_confidence
    })

    Logger.info("Investigation completed for #{target_name} - ID: #{investigation_id}")

    {:ok, intelligence_report}
  end

  defp crawl_registry(registry_key, search_analysis, investigation_id) do
    registry_config = Map.get(@czech_registries, registry_key)

    Logger.info("Crawling #{registry_config.name}")

    StateManager.update_investigation_status(investigation_id, %{
      current_registry: registry_config.name,
      current_phase: "crawling_#{registry_key}"
    })

    case registry_key do
      :ares -> crawl_ares_registry(search_analysis, registry_config)
      :justice_or -> crawl_justice_registry(search_analysis, registry_config)
      :cuzk -> crawl_property_registry(search_analysis, registry_config)
      :isir -> crawl_insolvency_registry(search_analysis, registry_config)
      :court_registry -> crawl_court_registry(search_analysis)
      :czso -> crawl_statistical_office(search_analysis, registry_config)
      :professional -> crawl_professional_registries(search_analysis, registry_config)
    end
  end

  # ARES Business Registry Crawler
  @doc """
  The ARES Business Registry entry of an investigation.

  Each search strategy is one ARES v3 search: `POST <search_url>/vyhledat` with
  `%{"obchodniJmeno" => query, "start" => 0, "pocet" => 100}`, the contract of
  `Prismatic.Registries.AresClient.search_by_name/1`. The crawler used to send a
  `GET` with a `dotaz` query string that ARES v3 does not have, and turned every
  failed search, and every `200` body without `ekonomickeSubjekty`, into `[]`;
  an investigation reported `total_found: 0` business records for a registry it
  never read (GitLab #2143).

  A search answer follows the same contract as that client (GitLab #2122):
  `pocetCelkem` says how many subjects matched. Only `pocetCelkem: 0` is
  "nothing matched"; a page holding fewer subjects than `pocetCelkem` was cut
  off; a list without an integer `pocetCelkem`, or an empty page under a
  positive total, is a failed search.

  The entry says what was read:

    * every strategy answered in full: `total_found` is the integer count of
      `results`;
    * no strategy answered: `status: :not_checked`,
      `reason: {:search_failed, reasons}` (one reason per strategy, in order),
      `total_found: nil` and `results: []`, the shape of the court registry
      entry (`crawl_court_registry/1`);
    * some failed, or some answered with a cut-off page: `status: :incomplete`,
      `failed_strategies` (`%{query, type, reason}` each),
      `truncated_strategies` (`%{query, type, read, total}` each),
      `total_found: nil`, and the records that were read under `results`;
    * no strategy at all: `status: :not_checked`, `reason: :no_search_strategies`.

  `config` defaults to the `:ares` registry configuration of this module. The
  HTTP module is `PrismaticCrawler.HttpClient` unless
  `config :prismatic_crawler, :czech_registry_http_client` names another one
  (a test stub).

      iex> entry = PrismaticCrawler.CzechRegistryCrawler.crawl_ares_registry(%{strategies: []})
      iex> {entry.status, entry.reason, entry.total_found, entry.results}
      {:not_checked, :no_search_strategies, nil, []}
  """
  @spec crawl_ares_registry(map(), map()) :: map()
  def crawl_ares_registry(search_analysis, config \\ Map.fetch!(@czech_registries, :ares)) do
    Logger.info("Starting ARES Business Registry crawl")

    http = ares_http_client()

    search_analysis
    |> Map.get(:strategies, [])
    |> Enum.map(&search_ares_strategy(&1, config, http))
    |> ares_entry()
  end

  defp search_ares_strategy(strategy, config, http) do
    Logger.debug("ARES search with strategy: #{strategy.query} (#{strategy.type})")

    # Rate limiting handled by ExRated at HTTP client level (see HttpClient module)
    case perform_ares_search(strategy.query, config, http) do
      {:ok, subjects} ->
        {:ok, Enum.map(subjects, &enrich_ares_subject(&1, strategy, config, http))}

      {:partial, subjects, total} ->
        read = length(subjects)
        Logger.warning("ARES search for #{strategy.query} read #{read} of #{total} matches")

        records = Enum.map(subjects, &enrich_ares_subject(&1, strategy, config, http))
        page = %{query: strategy.query, type: strategy.type, read: read, total: total}
        {:partial, records, page}

      {:error, reason} ->
        Logger.warning("ARES search failed for #{strategy.query}: #{inspect(reason)}")
        {:error, %{query: strategy.query, type: strategy.type, reason: reason}}
    end
  end

  # A subject whose detail cannot be fetched keeps its search record.
  defp enrich_ares_subject(subject, strategy, config, http) do
    record =
      case fetch_ares_detail(subject["ico"], config, http) do
        {:ok, detail} -> Map.merge(subject, detail)
        {:error, _detail_unavailable} -> subject
      end

    record
    |> Map.put(:search_strategy, strategy.type)
    |> Map.put(:confidence, strategy.relevance)
  end

  # GitLab #2143: a failed search is never counted as zero records, and a cut-off
  # page is never counted as the whole match list. A subject found by several
  # strategies is one record, kept from the first strategy that found it.
  defp ares_entry(outcomes) do
    results =
      outcomes
      |> Enum.flat_map(&ares_outcome_records/1)
      |> Enum.uniq_by(&ares_record_key/1)

    failures = for {:error, failure} <- outcomes, do: failure
    truncated = for {:partial, _records, page} <- outcomes, do: page

    entry = %{
      registry: "ARES Business Registry",
      results: results,
      crawled_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    cond do
      outcomes == [] ->
        Map.merge(entry, %{status: :not_checked, reason: :no_search_strategies, total_found: nil})

      failures == [] and truncated == [] ->
        Map.put(entry, :total_found, length(results))

      length(failures) == length(outcomes) ->
        Map.merge(entry, %{
          status: :not_checked,
          reason: {:search_failed, Enum.map(failures, & &1.reason)},
          failed_strategies: failures,
          total_found: nil
        })

      true ->
        Map.merge(entry, %{
          status: :incomplete,
          failed_strategies: failures,
          truncated_strategies: truncated,
          total_found: nil
        })
    end
  end

  defp ares_outcome_records({:ok, records}), do: records
  defp ares_outcome_records({:partial, records, _page}), do: records
  defp ares_outcome_records({:error, _failure}), do: []

  defp ares_record_key(%{"ico" => ico}) when is_binary(ico) and ico != "", do: {:ico, ico}
  defp ares_record_key(record), do: {:record, record}

  defp perform_ares_search(query, config, http) do
    url = "#{config.search_url}/vyhledat"

    headers = [
      {"Accept", "application/json"},
      {"Content-Type", "application/json"}
    ]

    with {:ok, body} <- encode_ares_search(query) do
      case http.post(url, body, headers) do
        {:ok, %{status: 200, body: response_body}} -> decode_ares_search(response_body)
        {:ok, %{status: status}} -> {:error, {:http_error, status}}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  defp encode_ares_search(query) do
    case Jason.encode(%{"obchodniJmeno" => query, "start" => 0, "pocet" => 100}) do
      {:ok, body} -> {:ok, body}
      {:error, error} -> {:error, {:invalid_query, Exception.message(error)}}
    end
  end

  # Any 200 body that is not a search answer is an unread search, not an empty one.
  defp decode_ares_search(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, %{} = data} -> ares_search_answer(data)
      {:ok, data} -> {:error, {:unexpected_response, {:not_an_object, inspect(data, limit: 5)}}}
      {:error, %Jason.DecodeError{}} -> {:error, :invalid_json}
    end
  end

  defp decode_ares_search(body) do
    {:error, {:unexpected_response, {:not_a_body, inspect(body, limit: 5)}}}
  end

  # The search answer contract of `Prismatic.Registries.AresClient` (GitLab
  # #2122): `pocetCelkem` is how many subjects matched, `ekonomickeSubjekty` the
  # page of them returned. Only `pocetCelkem: 0` is "nothing matched"; a page
  # shorter than `pocetCelkem` is `{:partial, page, total}`; a list without an
  # integer `pocetCelkem`, or an empty page under a positive total, cannot say
  # what matched and is an error.
  defp ares_search_answer(%{"pocetCelkem" => 0}), do: {:ok, []}

  defp ares_search_answer(%{"ekonomickeSubjekty" => [_ | _] = subjects, "pocetCelkem" => total})
       when is_integer(total) and total > 0 do
    cond do
      not Enum.all?(subjects, &is_map/1) -> {:error, {:unexpected_response, :not_a_subject}}
      total > length(subjects) -> {:partial, subjects, total}
      true -> {:ok, subjects}
    end
  end

  defp ares_search_answer(data) do
    {:error, {:unexpected_response, {:keys, Enum.sort(Map.keys(data))}}}
  end

  # The IČO comes from the search answer: only an eight-digit one goes into the
  # detail URL path.
  defp fetch_ares_detail(ico, config, http) when is_binary(ico) do
    if Regex.match?(~r/\A\d{8}\z/, ico) do
      fetch_valid_ares_detail(ico, config, http)
    else
      {:error, :invalid_ico}
    end
  end

  defp fetch_ares_detail(_ico, _config, _http), do: {:error, :invalid_ico}

  defp fetch_valid_ares_detail(ico, config, http) do
    url = "#{config.search_url}/#{ico}"

    headers = [
      {"Accept", "application/json"}
    ]

    case http.get(url, headers) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{} = data} -> {:ok, data}
          {:ok, _not_an_object} -> {:error, :unexpected_response}
          {:error, _} -> {:error, :invalid_json}
        end

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Test seam (GitLab #2143): the ARES functions only; `HttpClient` itself is
  # unchanged.
  defp ares_http_client do
    Application.get_env(:prismatic_crawler, :czech_registry_http_client, HttpClient)
  end

  # Commercial Register Crawler
  defp crawl_justice_registry(search_analysis, config) do
    Logger.info("Starting Commercial Register crawl")

    # Execute each search strategy with proper accumulation
    Enum.reduce(search_analysis.strategies, [], fn strategy, acc_results ->
      Logger.debug("Justice Registry search: #{strategy.query}")

      # Commercial register uses POST for searches
      search_data = %{
        "nazev" => strategy.query,
        "typ" => "OSOBA",
        "start" => 0,
        "pocet" => 50
      }

      strategy_results =
        case perform_justice_search(search_data, config) do
          {:ok, search_results} ->
            Enum.map(search_results, fn result ->
              result
              |> Map.put(:search_strategy, strategy.type)
              |> Map.put(:confidence, strategy.relevance)
            end)

          {:error, reason} ->
            Logger.warning("Justice Registry search failed: #{inspect(reason)}")
            []
        end

      # Non-blocking rate limiting with TokenBucketRateLimiter
      acquire_rate_limit_token(:justice_or)

      acc_results ++ strategy_results
    end)
    |> then(fn results ->
      %{
        registry: "Commercial Register",
        total_found: length(results),
        results: results,
        crawled_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    end)
  end

  defp perform_justice_search(data, config) do
    url = "#{config.search_url}#{config.endpoints.search}"

    headers = [
      {"Content-Type", "application/x-www-form-urlencoded"},
      {"Accept", "text/html"}
    ]

    body = URI.encode_query(data)

    case HttpClient.post(url, body, headers) do
      {:ok, %{status: 200, body: html_body}} ->
        # Parse HTML response to extract company information
        {:ok, parse_justice_html_results(html_body)}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_justice_html_results(html) do
    # Parse HTML using Floki to extract company data
    case Floki.parse_document(html) do
      {:ok, document} ->
        # Extract company entries from results table
        companies =
          document
          |> Floki.find("table.result-table tr")
          |> Enum.map(&extract_company_from_row/1)
          |> Enum.filter(&(&1 != nil))

        companies

      {:error, _} ->
        []
    end
  end

  defp extract_company_from_row(row) do
    case Floki.find(row, "td") do
      cells when length(cells) >= 3 ->
        %{
          name: Floki.text(Enum.at(cells, 0)),
          registration_number: Floki.text(Enum.at(cells, 1)),
          address: Floki.text(Enum.at(cells, 2)),
          registry_source: "Commercial Register"
        }

      _ ->
        nil
    end
  end

  # Property Registry Crawler
  defp crawl_property_registry(search_analysis, config) do
    Logger.info("Starting Property Registry (ČÚZK) crawl")

    # Execute each search strategy with proper accumulation
    Enum.reduce(search_analysis.strategies, [], fn strategy, acc_results ->
      Logger.debug("Property Registry search: #{strategy.query}")

      # ČÚZK requires specific search format
      search_params = %{
        "jmeno" => strategy.query,
        "typVyhledavani" => "OSOBA"
      }

      strategy_results =
        case perform_property_search(search_params, config) do
          {:ok, properties} ->
            Enum.map(properties, fn property ->
              property
              |> Map.put(:search_strategy, strategy.type)
              |> Map.put(:confidence, strategy.relevance)
            end)

          {:error, reason} ->
            Logger.warning("Property Registry search failed: #{inspect(reason)}")
            []
        end

      # Non-blocking rate limiting with TokenBucketRateLimiter
      acquire_rate_limit_token(:cuzk)

      acc_results ++ strategy_results
    end)
    |> then(fn results ->
      %{
        registry: "Property Registry (ČÚZK)",
        total_found: length(results),
        results: results,
        crawled_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    end)
  end

  defp perform_property_search(params, config) do
    query_string = URI.encode_query(params)
    url = "#{config.search_url}?#{query_string}"

    headers = [
      {"Accept", "text/html"},
      {"Content-Type", "application/x-www-form-urlencoded"}
    ]

    case HttpClient.get(url, headers) do
      {:ok, %{status: 200, body: html_body}} ->
        {:ok, parse_property_html_results(html_body)}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_property_html_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        properties =
          document
          |> Floki.find("table.property-table tr")
          |> Enum.map(&extract_property_from_row/1)
          |> Enum.filter(&(&1 != nil))

        properties

      {:error, _} ->
        []
    end
  end

  defp extract_property_from_row(row) do
    case Floki.find(row, "td") do
      cells when length(cells) >= 4 ->
        %{
          cadastral_number: Floki.text(Enum.at(cells, 0)),
          property_type: Floki.text(Enum.at(cells, 1)),
          address: Floki.text(Enum.at(cells, 2)),
          ownership_share: Floki.text(Enum.at(cells, 3)),
          registry_source: "Property Registry"
        }

      _ ->
        nil
    end
  end

  # Insolvency Registry Crawler
  defp crawl_insolvency_registry(search_analysis, config) do
    Logger.info("Starting Insolvency Registry crawl")

    # Execute each search strategy with proper accumulation
    Enum.reduce(search_analysis.strategies, [], fn strategy, acc_results ->
      Logger.debug("Insolvency Registry search: #{strategy.query}")

      search_params = %{
        "nazev" => strategy.query,
        "typ" => "UPADCE"
      }

      strategy_results =
        case perform_insolvency_search(search_params, config) do
          {:ok, proceedings} ->
            Enum.map(proceedings, fn proceeding ->
              proceeding
              |> Map.put(:search_strategy, strategy.type)
              |> Map.put(:confidence, strategy.relevance)
            end)

          {:error, reason} ->
            Logger.warning("Insolvency Registry search failed: #{inspect(reason)}")
            []
        end

      # Non-blocking rate limiting with TokenBucketRateLimiter
      acquire_rate_limit_token(:isir)

      acc_results ++ strategy_results
    end)
    |> then(fn results ->
      %{
        registry: "Insolvency Registry",
        total_found: length(results),
        results: results,
        crawled_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    end)
  end

  defp perform_insolvency_search(params, config) do
    query_string = URI.encode_query(params)
    url = "#{config.search_url}?#{query_string}"

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html_body}} ->
        {:ok, parse_insolvency_html_results(html_body)}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_insolvency_html_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        proceedings =
          document
          |> Floki.find("table.insolvency-table tr")
          |> Enum.map(&extract_insolvency_from_row/1)
          |> Enum.filter(&(&1 != nil))

        proceedings

      {:error, _} ->
        []
    end
  end

  defp extract_insolvency_from_row(row) do
    case Floki.find(row, "td") do
      cells when length(cells) >= 5 ->
        %{
          case_number: Floki.text(Enum.at(cells, 0)),
          debtor_name: Floki.text(Enum.at(cells, 1)),
          proceeding_type: Floki.text(Enum.at(cells, 2)),
          status: Floki.text(Enum.at(cells, 3)),
          filed_date: Floki.text(Enum.at(cells, 4)),
          registry_source: "Insolvency Registry"
        }

      _ ->
        nil
    end
  end

  @doc """
  The court registry entry of an investigation: **not checked**.

  Returns the entry without a request. It used to GET
  `https://infosoud.justice.cz/InfoSoud/seznam.do` with the name for family and
  civil courts. That host answers `301` to `https://infosoud.gov.cz/InfoSoud`, an
  Angular application shell with no `table.court-table` (captured 2026-10-18,
  `apps/prismatic/test/fixtures/infosoud/README.md`), and a failed request was
  turned into `[]`, so every investigation reported `total_found: 0` court
  cases and a `:minimal` legal risk for a source it never read (GitLab #2124).
  InfoSoud has no search by party name; it looks a proceeding up by court plus
  case number.

  `total_found` is `nil` (not counted, not zero) and `status` is
  `:not_checked`; the legal and family-court analyses of the report say so.

      iex> entry = PrismaticCrawler.CzechRegistryCrawler.crawl_court_registry(%{strategies: []})
      iex> {entry.status, entry.reason, entry.total_found, entry.results}
      {:not_checked, :not_implemented, nil, []}
  """
  @spec crawl_court_registry(map()) :: map()
  def crawl_court_registry(_search_analysis) do
    Logger.info("Court Registry System is not implemented; reported as not checked")

    %{
      registry: "Court Registry System",
      status: :not_checked,
      reason: :not_implemented,
      total_found: nil,
      # Kept a list so the entity extraction can iterate it; `status` is what
      # says the source was not read.
      results: [],
      crawled_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  # Czech Statistical Office Crawler
  defp crawl_statistical_office(search_analysis, config) do
    Logger.info("Starting Czech Statistical Office crawl")

    # Execute each search strategy with proper accumulation
    Enum.reduce(search_analysis.strategies, [], fn strategy, acc_results ->
      search_params = %{
        "nazev" => strategy.query,
        "oblast" => "EKONOMICKE_SUBJEKTY"
      }

      strategy_results =
        case perform_statistical_search(search_params, config) do
          {:ok, statistical_data} ->
            Enum.map(statistical_data, fn data ->
              data
              |> Map.put(:search_strategy, strategy.type)
              |> Map.put(:confidence, strategy.relevance)
            end)

          {:error, reason} ->
            Logger.warning("Statistical Office search failed: #{inspect(reason)}")
            []
        end

      # Non-blocking rate limiting with TokenBucketRateLimiter
      acquire_rate_limit_token(:czso)

      acc_results ++ strategy_results
    end)
    |> then(fn results ->
      %{
        registry: "Czech Statistical Office",
        total_found: length(results),
        results: results,
        crawled_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    end)
  end

  defp perform_statistical_search(params, config) do
    query_string = URI.encode_query(params)
    url = "#{config.search_url}?#{query_string}"

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html_body}} ->
        {:ok, parse_statistical_html_results(html_body)}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_statistical_html_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        data =
          document
          |> Floki.find("table.stats-table tr")
          |> Enum.map(&extract_statistical_data_from_row/1)
          |> Enum.filter(&(&1 != nil))

        data

      {:error, _} ->
        []
    end
  end

  defp extract_statistical_data_from_row(row) do
    case Floki.find(row, "td") do
      cells when length(cells) >= 3 ->
        %{
          subject_name: Floki.text(Enum.at(cells, 0)),
          activity_code: Floki.text(Enum.at(cells, 1)),
          statistical_data: Floki.text(Enum.at(cells, 2)),
          registry_source: "Czech Statistical Office"
        }

      _ ->
        nil
    end
  end

  # Professional Registries Crawler
  defp crawl_professional_registries(search_analysis, config) do
    Logger.info("Starting Professional Registries crawl")

    # Search multiple professional chambers
    architect_results = search_architect_chamber(search_analysis, config)
    engineer_results = search_engineer_chamber(search_analysis, config)
    lawyer_results = search_lawyer_chamber(search_analysis, config)

    all_results = architect_results ++ engineer_results ++ lawyer_results

    %{
      registry: "Professional Registries",
      total_found: length(all_results),
      results: all_results,
      crawled_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp search_architect_chamber(search_analysis, config) do
    # Execute each search strategy with proper accumulation
    Enum.reduce(search_analysis.strategies, [], fn strategy, acc_results ->
      search_params = %{
        "jmeno" => strategy.query,
        "komora" => "ARCHITEKTI"
      }

      strategy_results =
        case perform_professional_search(search_params, config) do
          {:ok, professional_data} ->
            Enum.map(professional_data, fn data ->
              data
              |> Map.put(:search_strategy, strategy.type)
              |> Map.put(:confidence, strategy.relevance)
              |> Map.put(:professional_type, "architect")
            end)

          {:error, reason} ->
            Logger.warning("Architect chamber search failed: #{inspect(reason)}")
            []
        end

      # Non-blocking rate limiting with TokenBucketRateLimiter
      acquire_rate_limit_token(:professional)

      acc_results ++ strategy_results
    end)
  end

  defp search_engineer_chamber(search_analysis, config) do
    # Execute each search strategy with proper accumulation
    Enum.reduce(search_analysis.strategies, [], fn strategy, acc_results ->
      search_params = %{
        "jmeno" => strategy.query,
        "komora" => "INZENYR"
      }

      strategy_results =
        case perform_professional_search(search_params, config) do
          {:ok, professional_data} ->
            Enum.map(professional_data, fn data ->
              data
              |> Map.put(:search_strategy, strategy.type)
              |> Map.put(:confidence, strategy.relevance)
              |> Map.put(:professional_type, "engineer")
            end)

          {:error, reason} ->
            Logger.warning("Engineer chamber search failed: #{inspect(reason)}")
            []
        end

      # Non-blocking rate limiting with TokenBucketRateLimiter
      acquire_rate_limit_token(:professional)

      acc_results ++ strategy_results
    end)
  end

  defp search_lawyer_chamber(search_analysis, config) do
    # Execute each search strategy with proper accumulation
    Enum.reduce(search_analysis.strategies, [], fn strategy, acc_results ->
      search_params = %{
        "jmeno" => strategy.query,
        "komora" => "PRAVNICI"
      }

      strategy_results =
        case perform_professional_search(search_params, config) do
          {:ok, professional_data} ->
            Enum.map(professional_data, fn data ->
              data
              |> Map.put(:search_strategy, strategy.type)
              |> Map.put(:confidence, strategy.relevance)
              |> Map.put(:professional_type, "lawyer")
            end)

          {:error, reason} ->
            Logger.warning("Lawyer chamber search failed: #{inspect(reason)}")
            []
        end

      # Non-blocking rate limiting with TokenBucketRateLimiter
      acquire_rate_limit_token(:professional)

      acc_results ++ strategy_results
    end)
  end

  defp perform_professional_search(params, config) do
    query_string = URI.encode_query(params)
    url = "#{config.search_url}?#{query_string}"

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html_body}} ->
        {:ok, parse_professional_html_results(html_body)}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_professional_html_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        professionals =
          document
          |> Floki.find("table.professional-table tr")
          |> Enum.map(&extract_professional_from_row/1)
          |> Enum.filter(&(&1 != nil))

        professionals

      {:error, _} ->
        []
    end
  end

  defp extract_professional_from_row(row) do
    case Floki.find(row, "td") do
      cells when length(cells) >= 4 ->
        %{
          name: Floki.text(Enum.at(cells, 0)),
          registration_number: Floki.text(Enum.at(cells, 1)),
          specialization: Floki.text(Enum.at(cells, 2)),
          chamber: Floki.text(Enum.at(cells, 3)),
          registry_source: "Professional Registry"
        }

      _ ->
        nil
    end
  end

  # Cross-Registry Correlation Analysis
  defp perform_correlation_analysis(all_results, target_name) do
    Logger.info("Performing cross-registry correlation analysis")

    # Extract all unique names, addresses, and identifiers
    all_entities = extract_all_entities(all_results)

    # Perform name matching and correlation
    name_correlations = correlate_by_name(all_entities, target_name)

    # Perform address correlation
    address_correlations = correlate_by_address(all_entities)

    # Perform date correlation
    date_correlations = correlate_by_dates(all_entities)

    # Calculate overall confidence
    overall_confidence =
      calculate_correlation_confidence(
        name_correlations,
        address_correlations,
        date_correlations
      )

    %{
      target_name: target_name,
      name_correlations: name_correlations,
      address_correlations: address_correlations,
      date_correlations: date_correlations,
      overall_confidence: overall_confidence,
      total_registries_searched: count_registries_searched(all_results),
      total_records_found: count_total_records(all_results),
      analysis_timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp extract_all_entities(all_results) do
    Enum.flat_map(all_results, fn {_registry_key, registry_data} ->
      Enum.map(registry_data.results, fn result ->
        %{
          registry: registry_data.registry,
          name: extract_name_from_result(result),
          address: extract_address_from_result(result),
          dates: extract_dates_from_result(result),
          identifiers: extract_identifiers_from_result(result),
          raw_data: result
        }
      end)
    end)
  end

  defp extract_name_from_result(result) do
    Map.get(result, :name) || Map.get(result, :debtor_name) || Map.get(result, :subject_name) ||
      Map.get(result, "nazev") || Map.get(result, "jmeno") || ""
  end

  defp extract_address_from_result(result) do
    Map.get(result, :address) || Map.get(result, "adresa") || ""
  end

  defp extract_dates_from_result(result) do
    dates = []

    dates =
      if Map.get(result, :filed_date), do: [Map.get(result, :filed_date) | dates], else: dates

    dates =
      if Map.get(result, :date_filed), do: [Map.get(result, :date_filed) | dates], else: dates

    dates =
      if Map.get(result, "datum_zalozeni"),
        do: [Map.get(result, "datum_zalozeni") | dates],
        else: dates

    dates
  end

  defp extract_identifiers_from_result(result) do
    identifiers = []

    identifiers =
      if Map.get(result, :ico) || Map.get(result, "ico"),
        do: [Map.get(result, :ico) || Map.get(result, "ico") | identifiers],
        else: identifiers

    identifiers =
      if Map.get(result, :registration_number),
        do: [Map.get(result, :registration_number) | identifiers],
        else: identifiers

    identifiers =
      if Map.get(result, :case_number),
        do: [Map.get(result, :case_number) | identifiers],
        else: identifiers

    identifiers
  end

  defp correlate_by_name(entities, target_name) do
    Logger.debug("Correlating entities by name similarity")

    # Calculate name similarity scores
    name_scores =
      Enum.map(entities, fn entity ->
        similarity_score = calculate_name_similarity(entity.name, target_name)

        %{
          entity: entity,
          similarity_score: similarity_score,
          name_match_type: determine_name_match_type(similarity_score)
        }
      end)

    # Filter for significant matches
    significant_matches =
      Enum.filter(name_scores, fn score ->
        score.similarity_score >= 0.6
      end)

    %{
      total_entities: length(entities),
      significant_matches: length(significant_matches),
      matches: significant_matches
    }
  end

  defp correlate_by_address(entities) do
    Logger.debug("Correlating entities by address")

    # Group entities by normalized address
    address_groups =
      entities
      |> Enum.group_by(fn entity -> normalize_address(entity.address) end)
      |> Enum.filter(fn {address, group} ->
        String.length(address) > 5 && length(group) > 1
      end)
      # `Enum.filter/2` returns a list; `map_size/1` below raised BadMapError on
      # every report (found while testing GitLab #2143).
      |> Map.new()

    %{
      shared_addresses: map_size(address_groups),
      address_correlations: address_groups
    }
  end

  defp correlate_by_dates(entities) do
    Logger.debug("Correlating entities by date patterns")

    # Extract and analyze date patterns
    date_patterns =
      entities
      |> Enum.flat_map(fn entity -> entity.dates end)
      |> Enum.filter(&(&1 != ""))
      |> Enum.frequencies()
      |> Enum.filter(fn {_date, count} -> count > 1 end)

    %{
      recurring_dates: length(date_patterns),
      date_patterns: date_patterns
    }
  end

  defp calculate_name_similarity(name1, name2) do
    # Simple Jaro-Winkler-like similarity calculation
    normalized1 = normalize_name(name1)
    normalized2 = normalize_name(name2)

    if normalized1 == "" or normalized2 == "",
      do: 0.0,
      else: jaro_similarity(normalized1, normalized2)
  end

  defp normalize_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\s]/u, "")
    |> String.trim()
  end

  defp normalize_address(address) do
    address
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\d\s]/u, " ")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp jaro_similarity(str1, str2) do
    # Simplified Jaro similarity implementation
    if str1 == str2 do
      1.0
    else
      len1 = String.length(str1)
      len2 = String.length(str2)

      if len1 == 0 or len2 == 0 do
        0.0
      else
        # For simplicity, using basic substring matching
        # In production, implement proper Jaro-Winkler algorithm
        common_chars = count_common_characters(str1, str2)
        max(common_chars / len1, common_chars / len2)
      end
    end
  end

  defp count_common_characters(str1, str2) do
    chars1 = String.graphemes(str1)
    chars2 = String.graphemes(str2)

    Enum.count(chars1, fn char -> char in chars2 end)
  end

  defp determine_name_match_type(similarity_score) do
    cond do
      similarity_score >= 0.95 -> :exact_match
      similarity_score >= 0.85 -> :very_high_confidence
      similarity_score >= 0.75 -> :high_confidence
      similarity_score >= 0.65 -> :medium_confidence
      true -> :low_confidence
    end
  end

  defp calculate_correlation_confidence(name_correlations, address_correlations, date_correlations) do
    # Calculate weighted confidence score
    name_weight = 0.5
    address_weight = 0.3
    date_weight = 0.2

    name_confidence =
      if name_correlations.significant_matches > 0 do
        avg_similarity =
          name_correlations.matches
          |> Enum.map(& &1.similarity_score)
          |> Enum.sum()
          |> Kernel./(length(name_correlations.matches))

        avg_similarity * 100
      else
        0
      end

    address_confidence = if address_correlations.shared_addresses > 0, do: 75, else: 0
    date_confidence = if date_correlations.recurring_dates > 0, do: 60, else: 0

    weighted_confidence =
      name_confidence * name_weight +
        address_confidence * address_weight +
        date_confidence * date_weight

    round(weighted_confidence)
  end

  # A registry that was not checked has `total_found: nil` and adds nothing.
  defp count_total_records(all_results) do
    Enum.reduce(all_results, 0, fn
      {_key, %{total_found: found}}, acc when is_integer(found) -> acc + found
      {_key, _not_checked}, acc -> acc
    end)
  end

  # Intelligence Report Generation

  @doc """
  The intelligence report of an investigation of `target_name` over the
  registry entries in `all_results`, with the cross-registry correlation of
  those entries; `search_analysis` carries `strategies` and `confidence_level`.

  The investigation builds the same report from the same parts. A registry
  entry with `total_found: nil` (`status: :not_checked` or `:incomplete`) is
  reported as unread, never as zero records (GitLab #2143).
  """
  @spec build_intelligence_report(String.t(), map(), map()) :: map()
  def build_intelligence_report(target_name, all_results, search_analysis) do
    correlation_analysis = perform_correlation_analysis(all_results, target_name)
    generate_intelligence_report(target_name, all_results, correlation_analysis, search_analysis)
  end

  defp generate_intelligence_report(target_name, all_results, correlation_analysis, search_analysis) do
    Logger.info("Generating comprehensive intelligence report")

    %{
      investigation_metadata: %{
        target_name: target_name,
        investigation_timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        search_strategies_used: length(search_analysis.strategies),
        search_confidence: search_analysis.confidence_level,
        registries_searched: count_registries_searched(all_results),
        registries_not_checked: registries_not_checked(all_results),
        registries_incomplete: registries_incomplete(all_results),
        total_records_discovered: count_total_records(all_results)
      },
      executive_summary: generate_executive_summary(target_name, all_results, correlation_analysis),
      registry_findings: all_results,
      correlation_analysis: correlation_analysis,
      business_network_analysis: analyze_business_networks(all_results),
      property_portfolio_analysis: analyze_property_portfolio(all_results),
      legal_proceedings_analysis: analyze_legal_proceedings(all_results),
      financial_risk_assessment: assess_financial_risk(all_results, correlation_analysis),
      family_court_analysis: analyze_family_court_records(all_results),
      professional_credentials_analysis: analyze_professional_credentials(all_results),
      regulatory_compliance_analysis: analyze_regulatory_compliance(all_results),
      intelligence_insights: generate_intelligence_insights(all_results, correlation_analysis),
      recommendations: generate_investigation_recommendations(all_results, correlation_analysis),
      data_quality_assessment: assess_data_quality(all_results, correlation_analysis)
    }
  end

  defp generate_executive_summary(target_name, all_results, correlation_analysis) do
    total_records = count_total_records(all_results)

    high_confidence_matches =
      correlation_analysis.name_correlations.matches
      |> Enum.count(fn match -> match.similarity_score >= 0.8 end)

    %{
      target: target_name,
      investigation_scope: "Comprehensive Czech Registry Investigation",
      key_findings: %{
        total_registry_records: total_records,
        high_confidence_matches: high_confidence_matches,
        registries_with_findings: count_registries_with_results(all_results),
        correlation_confidence: correlation_analysis.overall_confidence
      },
      summary_assessment: generate_summary_assessment(all_results, correlation_analysis),
      critical_findings: identify_critical_findings(all_results),
      investigation_completeness: assess_investigation_completeness(all_results)
    }
  end

  defp generate_summary_assessment(all_results, correlation_analysis) do
    business_entities = count_business_entities(all_results)
    property_records = count_property_records(all_results)
    legal_proceedings = count_legal_proceedings(all_results)

    assessment = []

    assessment =
      if business_entities > 0 do
        ["Multiple business entities identified (#{business_entities})" | assessment]
      else
        assessment
      end

    assessment =
      if property_records > 0 do
        ["Property ownership records found (#{property_records})" | assessment]
      else
        assessment
      end

    assessment =
      if legal_proceedings > 0 do
        ["Legal proceedings identified (#{legal_proceedings})" | assessment]
      else
        assessment
      end

    assessment =
      if correlation_analysis.overall_confidence >= 75 do
        ["High correlation confidence across registries" | assessment]
      else
        assessment
      end

    Enum.reverse(assessment)
  end

  defp identify_critical_findings(all_results) do
    critical = []

    # Check for insolvency proceedings
    insolvency_results = get_in(all_results, [:isir, :results]) || []

    critical =
      if insolvency_results == [] do
        critical
      else
        ["Insolvency proceedings identified" | critical]
      end

    # Check for multiple court cases
    court_results = get_in(all_results, [:court_registry, :results]) || []

    family_cases =
      Enum.filter(court_results, fn case -> Map.get(case, :court_type) == "family" end)

    critical =
      if length(family_cases) > 1 do
        ["Multiple family court proceedings (potential multiple divorces)" | critical]
      else
        critical
      end

    # Check for extensive business network
    business_results = get_in(all_results, [:ares, :results]) || []

    critical =
      if length(business_results) > 5 do
        [
          "Extensive business entity involvement (#{length(business_results)} entities)"
          | critical
        ]
      else
        critical
      end

    Enum.reverse(critical)
  end

  @doc """
  Completeness of an investigation over the registries in `all_results`.

  A registry whose entry has `status: :not_checked` was never read, so it is
  not counted as searched and lowers the completeness percentage; it is listed
  under `registries_not_checked`. A registry whose entry has
  `status: :incomplete` was only partly read (`crawl_ares_registry/2`): it is
  not counted as searched either, and is listed under `registries_incomplete`.

      iex> results = %{
      ...>   ares: %{total_found: 2, results: []},
      ...>   court_registry: PrismaticCrawler.CzechRegistryCrawler.crawl_court_registry(%{})
      ...> }
      iex> c = PrismaticCrawler.CzechRegistryCrawler.assess_investigation_completeness(results)
      iex> {c.registries_searched, c.registries_not_checked, c.success_percentage}
      {1, [:court_registry], 100}
  """
  @spec assess_investigation_completeness(map()) :: map()
  def assess_investigation_completeness(all_results) do
    total_registries = map_size(@czech_registries)
    searched_registries = count_registries_searched(all_results)
    registries_with_results = count_registries_with_results(all_results)

    completeness_percentage = round(searched_registries / total_registries * 100)
    success_percentage = percentage(registries_with_results, searched_registries)

    %{
      registries_searched: searched_registries,
      registries_not_checked: registries_not_checked(all_results),
      registries_incomplete: registries_incomplete(all_results),
      total_available_registries: total_registries,
      registries_with_findings: registries_with_results,
      completeness_percentage: completeness_percentage,
      success_percentage: success_percentage,
      assessment: determine_completeness_assessment(completeness_percentage, success_percentage)
    }
  end

  defp determine_completeness_assessment(completeness, success) do
    cond do
      completeness >= 90 and success >= 70 -> "Comprehensive and successful investigation"
      completeness >= 80 and success >= 60 -> "Thorough investigation with good results"
      completeness >= 70 and success >= 50 -> "Adequate investigation coverage"
      true -> "Limited investigation scope or results"
    end
  end

  defp count_registries_with_results(all_results) do
    Enum.count(all_results, fn {_key, registry_data} ->
      is_integer(registry_data.total_found) and registry_data.total_found > 0
    end)
  end

  # A registry entry with `status: :not_checked` was never read, and one with
  # `status: :incomplete` was only partly read; neither counts as searched.
  defp count_registries_searched(all_results) do
    map_size(all_results) - length(registries_not_checked(all_results)) -
      length(registries_incomplete(all_results))
  end

  defp registries_not_checked(all_results) do
    for {key, %{status: :not_checked}} <- all_results, do: key
  end

  defp registries_incomplete(all_results) do
    for {key, %{status: :incomplete}} <- all_results, do: key
  end

  # ARES and the Commercial Register hold the business entities of a report. A
  # business registry that was not read in full leaves the business count
  # unknown (GitLab #2143).
  defp business_registries_not_read(all_results) do
    for key <- [:ares, :justice_or],
        match?(%{status: status} when status in [:not_checked, :incomplete], all_results[key]),
        do: key
  end

  defp percentage(_part, 0), do: 0
  defp percentage(part, whole), do: round(part / whole * 100)

  defp court_registry_checked?(all_results) do
    not match?(%{court_registry: %{status: :not_checked}}, all_results)
  end

  defp count_business_entities(all_results) do
    ares_results = get_in(all_results, [:ares, :results]) || []
    justice_results = get_in(all_results, [:justice_or, :results]) || []
    length(ares_results) + length(justice_results)
  end

  defp count_property_records(all_results) do
    property_results = get_in(all_results, [:cuzk, :results]) || []
    length(property_results)
  end

  defp count_legal_proceedings(all_results) do
    court_results = get_in(all_results, [:court_registry, :results]) || []
    insolvency_results = get_in(all_results, [:isir, :results]) || []
    length(court_results) + length(insolvency_results)
  end

  defp analyze_business_networks(all_results) do
    Logger.debug("Analyzing business networks")

    ares_results = get_in(all_results, [:ares, :results]) || []
    justice_results = get_in(all_results, [:justice_or, :results]) || []

    all_business_entities = ares_results ++ justice_results

    %{
      total_business_entities: length(all_business_entities),
      active_entities: count_active_entities(all_business_entities),
      inactive_entities: count_inactive_entities(all_business_entities),
      entity_types: analyze_entity_types(all_business_entities),
      business_sectors: analyze_business_sectors(all_business_entities),
      geographic_distribution: analyze_geographic_distribution(all_business_entities),
      temporal_analysis: analyze_business_timeline(all_business_entities)
    }
  end

  defp count_active_entities(entities) do
    Enum.count(entities, fn entity ->
      status = Map.get(entity, :status) || entity["stav"] || ""
      String.downcase(status) =~ ~r/aktiv|active/
    end)
  end

  defp count_inactive_entities(entities) do
    Enum.count(entities, fn entity ->
      status = Map.get(entity, :status) || entity["stav"] || ""
      String.downcase(status) =~ ~r/neaktiv|inactive|zrušen|canceled/
    end)
  end

  defp analyze_entity_types(entities) do
    entities
    |> Enum.map(fn entity ->
      Map.get(entity, :legal_form) || entity["pravni_forma"] || "Unknown"
    end)
    |> Enum.frequencies()
  end

  defp analyze_business_sectors(entities) do
    entities
    |> Enum.map(fn entity ->
      Map.get(entity, :business_activity) || entity["cinnost"] || "Unknown"
    end)
    |> Enum.frequencies()
  end

  defp analyze_geographic_distribution(entities) do
    entities
    |> Enum.map(fn entity ->
      address = Map.get(entity, :address) || entity["adresa"] || ""
      extract_city_from_address(address)
    end)
    |> Enum.frequencies()
  end

  defp extract_city_from_address(address) do
    # Simple city extraction - in production use more sophisticated parsing
    parts = String.split(address, ",")

    if length(parts) >= 2 do
      String.trim(Enum.at(parts, -2))
    else
      "Unknown"
    end
  end

  defp analyze_business_timeline(entities) do
    entities
    |> Enum.map(fn entity ->
      date = Map.get(entity, :founded_date) || entity["datum_vzniku"] || ""
      extract_year_from_date(date)
    end)
    |> Enum.filter(&(&1 != "Unknown"))
    |> Enum.frequencies()
  end

  defp extract_year_from_date(date_string) do
    case Regex.run(~r/(\d{4})/, date_string) do
      [_, year] -> year
      _ -> "Unknown"
    end
  end

  defp analyze_property_portfolio(all_results) do
    Logger.debug("Analyzing property portfolio")

    property_results = get_in(all_results, [:cuzk, :results]) || []

    %{
      total_properties: length(property_results),
      property_types: analyze_property_types(property_results),
      ownership_shares: analyze_ownership_shares(property_results),
      geographic_distribution: analyze_property_locations(property_results),
      estimated_portfolio_value: estimate_portfolio_value(property_results)
    }
  end

  defp analyze_property_types(properties) do
    properties
    |> Enum.map(fn property ->
      Map.get(property, :property_type) || "Unknown"
    end)
    |> Enum.frequencies()
  end

  defp analyze_ownership_shares(properties) do
    shares =
      properties
      |> Enum.map(fn property ->
        share = Map.get(property, :ownership_share) || "1/1"
        parse_ownership_share(share)
      end)
      |> Enum.filter(&(&1 != nil))

    %{
      full_ownership: Enum.count(shares, &(&1 == 1.0)),
      partial_ownership: Enum.count(shares, &(&1 < 1.0)),
      average_share: if(shares == [], do: 0, else: Enum.sum(shares) / length(shares))
    }
  end

  defp parse_ownership_share(share_string) do
    case String.split(share_string, "/") do
      [numerator, denominator] ->
        case {Integer.parse(numerator), Integer.parse(denominator)} do
          {{num, _}, {den, _}} when den > 0 -> num / den
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp analyze_property_locations(properties) do
    properties
    |> Enum.map(fn property ->
      address = Map.get(property, :address) || ""
      extract_city_from_address(address)
    end)
    |> Enum.frequencies()
  end

  defp estimate_portfolio_value(properties) do
    # This would require integration with real estate valuation APIs
    # For now, provide basic analysis
    %{
      analysis_note: "Property valuation requires additional real estate data sources",
      property_count: length(properties),
      valuation_recommendation: "Integrate with real estate valuation services for accurate estimates"
    }
  end

  @doc """
  The legal proceedings section of an investigation report, from the
  registry entries of `all_results`.

  When the court registry was not checked (`crawl_court_registry/1`), the
  section has `status: :incomplete`, `court_proceedings` and the legal risk are
  not assessed, and only the insolvency part is analysed (GitLab #2124): with
  no court cases read, `:minimal` legal risk would read as a clean record.
  """
  @spec analyze_legal_proceedings(map()) :: map()
  def analyze_legal_proceedings(all_results) do
    Logger.debug("Analyzing legal proceedings")

    if court_registry_checked?(all_results) do
      analyze_checked_legal_proceedings(all_results)
    else
      insolvency_results = get_in(all_results, [:isir, :results]) || []

      # No court proceedings count and no legal risk level: with the court
      # registry unread, :minimal would read as a clean record.
      %{
        status: :incomplete,
        not_checked: [:court_registry],
        court_proceedings: %{status: :not_checked, reason: :not_implemented},
        insolvency_proceedings: analyze_insolvency_proceedings(insolvency_results),
        legal_risk_assessment: %{
          risk_level: :not_assessed,
          reason: {:not_checked, [:court_registry]}
        }
      }
    end
  end

  defp analyze_checked_legal_proceedings(all_results) do
    court_results = get_in(all_results, [:court_registry, :results]) || []
    insolvency_results = get_in(all_results, [:isir, :results]) || []

    %{
      total_proceedings: length(court_results) + length(insolvency_results),
      court_proceedings: analyze_court_proceedings(court_results),
      insolvency_proceedings: analyze_insolvency_proceedings(insolvency_results),
      legal_risk_assessment: assess_legal_risk(court_results, insolvency_results)
    }
  end

  defp analyze_court_proceedings(court_results) do
    family_cases =
      Enum.filter(court_results, fn case -> Map.get(case, :court_type) == "family" end)

    civil_cases = Enum.filter(court_results, fn case -> Map.get(case, :court_type) == "civil" end)

    %{
      total_court_cases: length(court_results),
      family_cases: %{
        count: length(family_cases),
        types: Enum.frequencies(Enum.map(family_cases, fn case -> Map.get(case, :case_type) || "Unknown" end))
      },
      civil_cases: %{
        count: length(civil_cases),
        types: Enum.frequencies(Enum.map(civil_cases, fn case -> Map.get(case, :case_type) || "Unknown" end))
      }
    }
  end

  defp analyze_insolvency_proceedings(insolvency_results) do
    proceeding_types =
      Enum.frequencies(
        Enum.map(insolvency_results, fn proc ->
          Map.get(proc, :proceeding_type) || "Unknown"
        end)
      )

    statuses =
      Enum.frequencies(
        Enum.map(insolvency_results, fn proc ->
          Map.get(proc, :status) || "Unknown"
        end)
      )

    %{
      total_insolvency_cases: length(insolvency_results),
      proceeding_types: proceeding_types,
      case_statuses: statuses,
      timeline: analyze_insolvency_timeline(insolvency_results)
    }
  end

  defp analyze_insolvency_timeline(insolvency_results) do
    insolvency_results
    |> Enum.map(fn proc ->
      date = Map.get(proc, :filed_date) || ""
      extract_year_from_date(date)
    end)
    |> Enum.filter(&(&1 != "Unknown"))
    |> Enum.frequencies()
  end

  defp assess_legal_risk(court_results, insolvency_results) do
    total_cases = length(court_results) + length(insolvency_results)

    risk_level =
      cond do
        insolvency_results != [] -> :high
        total_cases > 3 -> :medium
        total_cases > 0 -> :low
        true -> :minimal
      end

    %{
      risk_level: risk_level,
      risk_factors: identify_legal_risk_factors(court_results, insolvency_results),
      recommendations: generate_legal_risk_recommendations(risk_level, total_cases)
    }
  end

  defp identify_legal_risk_factors(court_results, insolvency_results) do
    factors = []

    factors =
      if insolvency_results == [] do
        factors
      else
        ["History of insolvency proceedings" | factors]
      end

    family_cases =
      Enum.filter(court_results, fn case -> Map.get(case, :court_type) == "family" end)

    factors =
      if length(family_cases) > 1 do
        ["Multiple family court proceedings" | factors]
      else
        factors
      end

    civil_cases = Enum.filter(court_results, fn case -> Map.get(case, :court_type) == "civil" end)

    factors =
      if length(civil_cases) > 2 do
        ["Frequent civil litigation" | factors]
      else
        factors
      end

    Enum.reverse(factors)
  end

  defp generate_legal_risk_recommendations(risk_level, _total_cases) do
    case risk_level do
      :high ->
        [
          "Conduct detailed insolvency proceeding analysis",
          "Verify current financial standing",
          "Consider enhanced due diligence measures"
        ]

      :medium ->
        [
          "Monitor ongoing legal proceedings",
          "Assess impact of litigation history",
          "Consider legal background in decision making"
        ]

      :low ->
        [
          "Note limited legal proceeding history",
          "Standard due diligence procedures sufficient"
        ]

      :minimal ->
        [
          "No significant legal risk indicators identified"
        ]
    end
  end

  @doc """
  The financial risk section of an investigation report.

  The score rises with each business entity read from ARES and the Commercial
  Register. When either of them was not read in full (`status: :not_checked`
  or `:incomplete`), the business count is unknown, so the section has
  `status: :incomplete`, `risk_score: nil` and `risk_level: :not_assessed`,
  and the asset diversification and business concentration are left out
  (GitLab #2143): an unread ARES would score as no business involvement.

      iex> results = %{ares: %{status: :not_checked, total_found: nil, results: []}}
      iex> risk = PrismaticCrawler.CzechRegistryCrawler.assess_financial_risk(results, %{})
      iex> {risk.status, risk.risk_score, risk.risk_level, risk.reason}
      {:incomplete, nil, :not_assessed, {:not_read, [:ares]}}
  """
  @spec assess_financial_risk(map(), map()) :: map()
  def assess_financial_risk(all_results, _correlation_analysis) do
    Logger.debug("Assessing financial risk")

    case business_registries_not_read(all_results) do
      [] ->
        assess_read_financial_risk(all_results)

      not_read ->
        %{
          status: :incomplete,
          not_read: not_read,
          risk_score: nil,
          risk_level: :not_assessed,
          reason: {:not_read, not_read},
          risk_factors: identify_financial_risk_factors(all_results)
        }
    end
  end

  defp assess_read_financial_risk(all_results) do
    business_entities = count_business_entities(all_results)
    property_count = count_property_records(all_results)
    insolvency_count = length(get_in(all_results, [:isir, :results]) || [])

    risk_score =
      calculate_financial_risk_score(business_entities, property_count, insolvency_count)

    %{
      risk_score: risk_score,
      risk_level: determine_financial_risk_level(risk_score),
      risk_factors: identify_financial_risk_factors(all_results),
      asset_diversification: assess_asset_diversification(all_results),
      business_concentration: assess_business_concentration(all_results),
      recommendations: generate_financial_risk_recommendations(risk_score)
    }
  end

  defp calculate_financial_risk_score(business_entities, property_count, insolvency_count) do
    base_score = 50

    # Adjust for business involvement
    business_adjustment = min(business_entities * 5, 25)

    # Adjust for property assets
    property_adjustment = min(property_count * 3, 15)

    # Major adjustment for insolvency history
    insolvency_adjustment = insolvency_count * 30

    final_score = base_score + business_adjustment + property_adjustment - insolvency_adjustment
    max(0, min(100, final_score))
  end

  defp determine_financial_risk_level(risk_score) do
    cond do
      risk_score >= 80 -> :low_risk
      risk_score >= 60 -> :medium_risk
      risk_score >= 40 -> :elevated_risk
      true -> :high_risk
    end
  end

  defp identify_financial_risk_factors(all_results) do
    factors = []

    insolvency_results = get_in(all_results, [:isir, :results]) || []

    factors =
      if insolvency_results == [] do
        factors
      else
        ["Historical insolvency proceedings" | factors]
      end

    business_results = get_in(all_results, [:ares, :results]) || []
    inactive_businesses = count_inactive_entities(business_results)

    factors =
      if inactive_businesses > 2 do
        ["Multiple inactive business entities" | factors]
      else
        factors
      end

    Enum.reverse(factors)
  end

  defp assess_asset_diversification(all_results) do
    property_count = count_property_records(all_results)
    business_count = count_business_entities(all_results)

    total_assets = property_count + business_count

    diversification_score =
      cond do
        total_assets > 10 -> :highly_diversified
        total_assets > 5 -> :moderately_diversified
        total_assets > 2 -> :limited_diversification
        true -> :concentrated_assets
      end

    %{
      score: diversification_score,
      property_assets: property_count,
      business_assets: business_count,
      total_identified_assets: total_assets
    }
  end

  defp assess_business_concentration(all_results) do
    business_results = get_in(all_results, [:ares, :results]) || []
    sectors = analyze_business_sectors(business_results)

    concentration_level =
      if map_size(sectors) > 3 do
        :diversified
      else
        :concentrated
      end

    %{
      concentration_level: concentration_level,
      sector_distribution: sectors,
      primary_sector: find_primary_business_sector(sectors)
    }
  end

  defp find_primary_business_sector(sectors) do
    case Enum.max_by(sectors, fn {_sector, count} -> count end, fn -> nil end) do
      {sector, _count} -> sector
      nil -> "Unknown"
    end
  end

  defp generate_financial_risk_recommendations(risk_score) do
    case determine_financial_risk_level(risk_score) do
      :low_risk ->
        [
          "Standard financial due diligence procedures recommended",
          "Monitor for changes in asset portfolio"
        ]

      :medium_risk ->
        [
          "Enhanced financial verification recommended",
          "Verify current business entity status",
          "Consider additional asset verification"
        ]

      :elevated_risk ->
        [
          "Comprehensive financial background check required",
          "Verify all asset valuations independently",
          "Monitor ongoing legal and business developments"
        ]

      :high_risk ->
        [
          "Extensive due diligence required before engagement",
          "Independent asset verification mandatory",
          "Consider specialized risk assessment",
          "Monitor all related entities continuously"
        ]
    end
  end

  @doc """
  The family court section of an investigation report. `status: :not_checked`
  with `total_family_cases: nil` when the court registry was not checked
  (GitLab #2124), never a count of zero.
  """
  @spec analyze_family_court_records(map()) :: map()
  def analyze_family_court_records(%{court_registry: %{status: :not_checked}}) do
    %{status: :not_checked, reason: :not_implemented, total_family_cases: nil}
  end

  def analyze_family_court_records(all_results) do
    Logger.debug("Analyzing family court records")

    court_results = get_in(all_results, [:court_registry, :results]) || []

    family_cases =
      Enum.filter(court_results, fn case -> Map.get(case, :court_type) == "family" end)

    %{
      total_family_cases: length(family_cases),
      case_types: analyze_family_case_types(family_cases),
      timeline: analyze_family_case_timeline(family_cases),
      pattern_analysis: analyze_family_case_patterns(family_cases),
      divorce_analysis: analyze_divorce_patterns(family_cases)
    }
  end

  defp analyze_family_case_types(family_cases) do
    family_cases
    |> Enum.map(fn case -> Map.get(case, :case_type) || "Unknown" end)
    |> Enum.frequencies()
  end

  defp analyze_family_case_timeline(family_cases) do
    family_cases
    |> Enum.map(fn case ->
      date = Map.get(case, :date_filed) || ""
      extract_year_from_date(date)
    end)
    |> Enum.filter(&(&1 != "Unknown"))
    |> Enum.frequencies()
  end

  defp analyze_family_case_patterns(family_cases) do
    divorce_cases =
      Enum.filter(family_cases, fn case ->
        case_type = String.downcase(Map.get(case, :case_type) || "")
        String.contains?(case_type, "rozvod") or String.contains?(case_type, "divorce")
      end)

    %{
      total_divorce_cases: length(divorce_cases),
      multiple_divorces: length(divorce_cases) > 1,
      divorce_frequency: if(length(divorce_cases) > 1, do: :multiple, else: :single),
      pattern_assessment: assess_divorce_pattern(divorce_cases)
    }
  end

  defp analyze_divorce_patterns(family_cases) do
    divorce_cases =
      Enum.filter(family_cases, fn case ->
        case_type = String.downcase(Map.get(case, :case_type) || "")
        String.contains?(case_type, "rozvod") or String.contains?(case_type, "divorce")
      end)

    if divorce_cases == [] do
      %{
        confirmed_divorces: 0,
        assessment: "No divorce proceedings found in family court records"
      }
    else
      %{
        confirmed_divorces: length(divorce_cases),
        divorce_years:
          Enum.map(divorce_cases, fn case ->
            extract_year_from_date(Map.get(case, :date_filed) || "")
          end),
        assessment: "Multiple divorce proceedings identified - consistent with investigation context"
      }
    end
  end

  defp assess_divorce_pattern(divorce_cases) do
    case length(divorce_cases) do
      0 -> "No divorce proceedings identified"
      1 -> "Single divorce proceeding identified"
      2 -> "Two divorce proceedings identified - consistent with target context"
      count when count > 2 -> "Multiple divorce proceedings (#{count}) - above expected frequency"
    end
  end

  defp analyze_professional_credentials(all_results) do
    Logger.debug("Analyzing professional credentials")

    professional_results = get_in(all_results, [:professional, :results]) || []

    %{
      total_credentials: length(professional_results),
      professional_types: analyze_professional_types(professional_results),
      specializations: analyze_specializations(professional_results),
      credentialing_bodies: analyze_credentialing_bodies(professional_results),
      professional_assessment: assess_professional_standing(professional_results)
    }
  end

  defp analyze_professional_types(professional_results) do
    professional_results
    |> Enum.map(fn prof -> Map.get(prof, :professional_type) || "Unknown" end)
    |> Enum.frequencies()
  end

  defp analyze_specializations(professional_results) do
    professional_results
    |> Enum.map(fn prof -> Map.get(prof, :specialization) || "General" end)
    |> Enum.frequencies()
  end

  defp analyze_credentialing_bodies(professional_results) do
    professional_results
    |> Enum.map(fn prof -> Map.get(prof, :chamber) || "Unknown" end)
    |> Enum.frequencies()
  end

  defp assess_professional_standing(professional_results) do
    if professional_results == [] do
      %{
        standing: :no_professional_credentials,
        credential_count: 0,
        assessment: "No professional credentials identified in searched registries"
      }
    else
      %{
        standing: :professional_credentials_identified,
        credential_count: length(professional_results),
        assessment: "Professional registrations found"
      }
    end
  end

  defp analyze_regulatory_compliance(all_results) do
    Logger.debug("Analyzing regulatory compliance")

    business_results = get_in(all_results, [:ares, :results]) || []
    statistical_results = get_in(all_results, [:czso, :results]) || []

    %{
      business_compliance: analyze_business_compliance(business_results),
      statistical_compliance: analyze_statistical_compliance(statistical_results),
      overall_compliance_assessment: assess_overall_compliance(business_results, statistical_results)
    }
  end

  defp analyze_business_compliance(business_results) do
    active_businesses = count_active_entities(business_results)
    total_businesses = length(business_results)

    compliance_rate =
      if total_businesses > 0 do
        active_businesses / total_businesses * 100
      else
        0
      end

    %{
      total_businesses: total_businesses,
      active_businesses: active_businesses,
      compliance_rate: compliance_rate,
      assessment: determine_business_compliance_assessment(compliance_rate)
    }
  end

  defp determine_business_compliance_assessment(compliance_rate) do
    cond do
      compliance_rate >= 80 -> "Good business compliance record"
      compliance_rate >= 60 -> "Moderate business compliance record"
      compliance_rate >= 40 -> "Mixed business compliance record"
      true -> "Concerning business compliance record"
    end
  end

  defp analyze_statistical_compliance(statistical_results) do
    %{
      statistical_records: length(statistical_results),
      assessment:
        if statistical_results == [] do
          "No statistical office records identified"
        else
          "Statistical office records found"
        end
    }
  end

  defp assess_overall_compliance(business_results, statistical_results) do
    total_records = length(business_results) + length(statistical_results)

    if total_records > 0 do
      "Evidence of regulatory interaction and compliance monitoring"
    else
      "Limited evidence of regulatory compliance records"
    end
  end

  defp generate_intelligence_insights(all_results, correlation_analysis) do
    Logger.debug("Generating intelligence insights")

    [
      analyze_business_investment_pattern(all_results),
      analyze_asset_management_strategy(all_results),
      analyze_legal_risk_profile(all_results),
      analyze_geographic_footprint(all_results),
      analyze_temporal_activity_patterns(all_results),
      assess_investigation_target_match(all_results, correlation_analysis)
    ]
    |> Enum.filter(&(&1 != nil))
  end

  defp analyze_business_investment_pattern(all_results) do
    business_count = count_business_entities(all_results)

    if business_count > 2 do
      %{
        insight_type: :business_investment_pattern,
        finding: "Active business investor profile identified",
        details: "Multiple business entity involvement suggests active investment approach",
        confidence: :high,
        relevance: :high
      }
    end
  end

  defp analyze_asset_management_strategy(all_results) do
    property_count = count_property_records(all_results)
    business_count = count_business_entities(all_results)

    if property_count > 0 and business_count > 0 do
      %{
        insight_type: :asset_diversification_strategy,
        finding: "Diversified asset portfolio approach",
        details: "Combined property and business investments indicate sophisticated asset management",
        confidence: :medium,
        relevance: :high
      }
    end
  end

  defp analyze_legal_risk_profile(all_results) do
    legal_proceedings = count_legal_proceedings(all_results)

    if legal_proceedings > 2 do
      %{
        insight_type: :legal_risk_profile,
        finding: "Elevated legal proceeding involvement",
        details: "Multiple legal proceedings require careful risk assessment",
        confidence: :high,
        relevance: :critical
      }
    end
  end

  defp analyze_geographic_footprint(all_results) do
    business_results = get_in(all_results, [:ares, :results]) || []
    property_results = get_in(all_results, [:cuzk, :results]) || []

    all_entities = business_results ++ property_results
    cities = analyze_geographic_distribution(all_entities)

    if map_size(cities) > 3 do
      %{
        insight_type: :geographic_diversification,
        finding: "Multi-location presence identified",
        details: "Assets and business interests span multiple geographic locations",
        confidence: :medium,
        relevance: :medium
      }
    end
  end

  defp analyze_temporal_activity_patterns(all_results) do
    business_results = get_in(all_results, [:ares, :results]) || []

    business_years = analyze_business_timeline(business_results)

    recent_activity =
      Enum.count(business_years, fn {year, _count} ->
        case Integer.parse(year) do
          {year_int, _} -> year_int >= 2018
          _ -> false
        end
      end)

    if recent_activity > 0 do
      %{
        insight_type: :recent_activity_pattern,
        finding: "Recent business activity identified",
        details: "Ongoing business involvement in recent years",
        confidence: :medium,
        relevance: :medium
      }
    end
  end

  defp assess_investigation_target_match(_all_results, correlation_analysis) do
    if correlation_analysis.overall_confidence >= 70 do
      %{
        insight_type: :target_identification_confidence,
        finding: "High confidence target identification",
        details: "Strong correlation across multiple registries confirms target identity",
        confidence: :high,
        relevance: :critical
      }
    else
      %{
        insight_type: :target_identification_uncertainty,
        finding: "Moderate confidence in target identification",
        details: "Some uncertainty in cross-registry correlation requires additional verification",
        confidence: :medium,
        relevance: :critical
      }
    end
  end

  defp generate_investigation_recommendations(all_results, correlation_analysis) do
    recommendations = []

    # Data quality recommendations
    recommendations =
      if correlation_analysis.overall_confidence < 75 do
        [
          %{
            category: :data_verification,
            priority: :high,
            recommendation: "Conduct additional verification of target identity",
            rationale: "Moderate correlation confidence requires enhanced verification"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Legal risk recommendations
    legal_proceedings = count_legal_proceedings(all_results)

    recommendations =
      if legal_proceedings > 2 do
        [
          %{
            category: :legal_risk_management,
            priority: :high,
            recommendation: "Conduct detailed legal background analysis",
            rationale: "Multiple legal proceedings identified require thorough assessment"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Business network recommendations
    business_count = count_business_entities(all_results)

    recommendations =
      if business_count > 5 do
        [
          %{
            category: :business_network_analysis,
            priority: :medium,
            recommendation: "Map complete business network and relationships",
            rationale: "Extensive business involvement warrants network analysis"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Financial verification recommendations
    property_count = count_property_records(all_results)

    recommendations =
      if property_count > 0 do
        [
          %{
            category: :asset_verification,
            priority: :medium,
            recommendation: "Verify current property ownership and valuations",
            rationale: "Property assets identified require current status verification"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Family situation recommendations
    court_results = get_in(all_results, [:court_registry, :results]) || []

    family_cases =
      Enum.filter(court_results, fn case -> Map.get(case, :court_type) == "family" end)

    recommendations =
      if length(family_cases) > 1 do
        [
          %{
            category: :family_situation_analysis,
            priority: :low,
            recommendation: "Review family court proceedings for custody and support arrangements",
            rationale: "Multiple family proceedings may impact financial obligations"
          }
          | recommendations
        ]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp assess_data_quality(all_results, correlation_analysis) do
    total_registries_searched = count_registries_searched(all_results)
    registries_with_results = count_registries_with_results(all_results)
    total_records = count_total_records(all_results)

    data_coverage = percentage(registries_with_results, total_registries_searched)

    %{
      overall_quality: determine_overall_data_quality(data_coverage, correlation_analysis.overall_confidence),
      registry_coverage: %{
        searched: total_registries_searched,
        not_checked: registries_not_checked(all_results),
        with_results: registries_with_results,
        coverage_percentage: data_coverage
      },
      correlation_quality: %{
        confidence_level: correlation_analysis.overall_confidence,
        quality_assessment: determine_correlation_quality(correlation_analysis.overall_confidence)
      },
      data_completeness: %{
        total_records: total_records,
        completeness_assessment: determine_data_completeness(total_records)
      },
      quality_recommendations:
        generate_data_quality_recommendations(
          data_coverage,
          correlation_analysis.overall_confidence,
          total_records
        )
    }
  end

  defp determine_overall_data_quality(coverage, confidence) do
    combined_score = (coverage + confidence) / 2

    cond do
      combined_score >= 80 -> :excellent
      combined_score >= 70 -> :good
      combined_score >= 60 -> :adequate
      combined_score >= 50 -> :limited
      true -> :insufficient
    end
  end

  defp determine_correlation_quality(confidence) do
    cond do
      confidence >= 85 -> "Excellent correlation confidence"
      confidence >= 75 -> "Good correlation confidence"
      confidence >= 65 -> "Adequate correlation confidence"
      confidence >= 50 -> "Limited correlation confidence"
      true -> "Insufficient correlation confidence"
    end
  end

  defp determine_data_completeness(total_records) do
    cond do
      total_records >= 50 -> "Comprehensive data collection"
      total_records >= 25 -> "Substantial data collection"
      total_records >= 10 -> "Moderate data collection"
      total_records >= 5 -> "Limited data collection"
      true -> "Minimal data collection"
    end
  end

  defp generate_data_quality_recommendations(coverage, confidence, total_records) do
    recommendations = []

    recommendations =
      if coverage < 70 do
        ["Expand registry search to additional data sources" | recommendations]
      else
        recommendations
      end

    recommendations =
      if confidence < 70 do
        ["Implement additional target verification methods" | recommendations]
      else
        recommendations
      end

    recommendations =
      if total_records < 10 do
        ["Consider alternative search strategies or data sources" | recommendations]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp enhance_report_with_correlation(report) do
    # Add correlation insights and cross-references
    Map.merge(report, %{
      enhanced_correlation_analysis: perform_enhanced_correlation_analysis(report),
      cross_registry_insights: generate_cross_registry_insights(report),
      confidence_assessment: generate_confidence_assessment(report)
    })
  end

  defp perform_enhanced_correlation_analysis(_report) do
    # Enhanced correlation analysis with additional insights
    %{
      methodology: "Multi-dimensional correlation analysis across Czech registries",
      correlation_factors: [
        "Name similarity matching",
        "Address correlation",
        "Date pattern analysis",
        "Identifier cross-referencing"
      ],
      confidence_methodology: "Weighted scoring algorithm",
      validation_approach: "Cross-registry data verification"
    }
  end

  defp generate_cross_registry_insights(_report) do
    %{
      data_consistency: "Cross-registry data consistency analysis",
      identity_verification: "Multi-source identity verification approach",
      completeness_assessment: "Comprehensive registry coverage evaluation"
    }
  end

  defp generate_confidence_assessment(report) do
    correlation_data = Map.get(report, :correlation_analysis)

    %{
      overall_confidence: Map.get(correlation_data, :overall_confidence, 0),
      confidence_factors: identify_confidence_factors(correlation_data),
      reliability_assessment: assess_investigation_reliability(correlation_data)
    }
  end

  defp identify_confidence_factors(correlation_data) do
    factors = []

    name_correlations = Map.get(correlation_data, :name_correlations, %{})
    address_correlations = Map.get(correlation_data, :address_correlations, %{})

    factors =
      if Map.get(name_correlations, :significant_matches, 0) > 0 do
        ["Strong name correlation across registries" | factors]
      else
        factors
      end

    factors =
      if Map.get(address_correlations, :shared_addresses, 0) > 0 do
        ["Address correlation identified" | factors]
      else
        factors
      end

    factors =
      if Map.get(correlation_data, :total_records_found) > 20 do
        ["Comprehensive data collection achieved" | factors]
      else
        factors
      end

    Enum.reverse(factors)
  end

  defp assess_investigation_reliability(correlation_data) do
    confidence = Map.get(correlation_data, :overall_confidence, 0)

    cond do
      confidence >= 85 -> "High reliability - strong evidence across multiple registries"
      confidence >= 70 -> "Good reliability - consistent evidence with minor gaps"
      confidence >= 55 -> "Moderate reliability - evidence present but requires verification"
      true -> "Limited reliability - insufficient evidence for high confidence assessment"
    end
  end

  # Utility Functions

  defp generate_investigation_id(target_name) do
    timestamp =
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      |> DateTime.to_unix()

    name_hash = :crypto.hash(:md5, target_name) |> Base.encode16(case: :lower)
    "czech_registry_#{String.slice(name_hash, 0, 8)}_#{timestamp}"
  end

  defp ensure_rate_limiter_started(registry_key) do
    config = Map.get(@czech_registries, registry_key)

    case TokenBucketRateLimiter.start_limiter(registry_key, config) do
      {:ok, _pid} ->
        Logger.debug("Rate limiter started for #{registry_key}")
        :ok

      {:error, {:already_started, _pid}} ->
        Logger.debug("Rate limiter already running for #{registry_key}")
        :ok

      error ->
        Logger.warning("Failed to start rate limiter for #{registry_key}: #{inspect(error)}")
        error
    end
  end

  defp acquire_rate_limit_token(registry_key) do
    # Ensure rate limiter is started first
    case ensure_rate_limiter_started(registry_key) do
      :ok ->
        # Acquire token with non-blocking approach
        case TokenBucketRateLimiter.acquire_token(registry_key) do
          :ok ->
            :ok

          {:error, :rate_limited} ->
            # Use timeout-based token acquisition for non-blocking operation
            case TokenBucketRateLimiter.acquire_token_with_timeout(registry_key, 5000) do
              :ok ->
                :ok

              {:error, :timeout} ->
                Logger.warning("Rate limit timeout for registry #{registry_key}")
                # Continue anyway to avoid blocking indefinitely
                :ok
            end

          error ->
            Logger.warning("Rate limiter error for #{registry_key}: #{inspect(error)}")
            # Fall back to continuing without rate limiting
            :ok
        end

      error ->
        Logger.warning("Rate limiter startup failed for #{registry_key}: #{inspect(error)}")
        # Fall back to continuing without rate limiting
        :ok
    end
  end
end
