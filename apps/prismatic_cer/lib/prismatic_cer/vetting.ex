defmodule PrismaticCer.Vetting do
  @moduledoc """
  Supplier vetting module for CER compliance.

  Implements comprehensive supplier due diligence as required by Law 266/2025 Sb. section 18:
  - Beneficial owner analysis (ultimate beneficial owners)
  - Financial health assessment from public filings
  - Legal status verification (insolvency, court cases, executions)
  - Sanctions screening
  - Supply chain risk assessment

  ## Vetting Depths

  - `:standard` - Standard due diligence: All sources, financial analysis, court cases, executions
  - `:comprehensive` - Full investigation: Subsidiaries, UBO analysis, financial health, media monitoring

  ## Risk Factors

  - **Legal Risk** - Insolvency, court cases, executions
  - **Financial Risk** - Capital adequacy, profitability indicators
  - **Ownership Risk** - Complex structures, offshore entities
  - **Operational Risk** - Business continuity, regulatory compliance

  ## Sources that could not be read (GitLab #2105)

  The court-cases and enforcement adapters
  (`PrismaticOsintSources.Adapters.Czech.CourtCases` and `.Executors`) answer
  `{:error, :not_implemented}`: Infosoud has no party-name search and no free enforcement
  register is wired. A source that answers with an error, or does not answer in time, is
  **not checked**: it is absent from `sources_checked`, listed in `sources_not_checked`, its
  data carries `checked: false` and `total: nil` (never `0`), and the result is
  `compliant: false` with `review_required: true` whatever the score. The same holds for ISIR,
  the Commercial Register, each sanctions list and the unreliable-payer register: an error
  there is listed in `sources_not_checked`, not counted as a clean answer.
  `sources_checked` names only sources a vetting queries.

  ## Hlídač státu and lookups that crash (GitLab #2120)

  Hlídač státu (`:hlidac_statu`) is read by the UBO intelligence lookup, and only for an
  akciová společnost (`UboIntelligence` marks the answer `hlidac_statu_consulted`). When it is
  consulted and does not answer, or the lookup itself fails or never answers, it is in
  `sources_not_checked` and the result is `compliant: false` with `review_required: true`,
  like every other unread source: its criminal-records check is what the "criminal conviction"
  condition reads. When it is not consulted (any other legal form) it is neither checked nor
  unread: it is left out of `sources_checked` and listed in `metadata.sources_not_consulted`,
  and it does not change compliance. Whether an unconsulted Hlídač státu should flip
  compliance is an open owner decision (#2120).

  Every lookup runs unlinked under a `Task.Supervisor` started for the vetting
  (`run_lookups/2`), so a lookup that raises or exits is left out of the vetting data, listed
  as not checked, and never takes the vetting (or its caller) down; it used to run under a
  linked `Task.async/1`. A lookup that reads no source of its own but feeds the score
  (`:legal_status`, `:beneficial_owners`, `:financial_health`, `:subsidiaries`) is listed in
  `sources_not_checked` under its own name when it did not answer, so a crashed UBO analysis
  is never scored as a clean ownership structure. A legal status without a registration
  status (`status: nil`) is listed as `:legal_status` too. `vet_supplier/2` runs the vetting itself the same way and answers
  `{:error, {:vetting_crashed, reason}}` when it crashes.

  ## Example

      {:ok, result} = Vetting.vet_supplier("12345678", depth: :comprehensive)

      result.risk_level
      # => :medium

      result.beneficial_owners
      # => [%{name: "Jan Novak", share: 75.0, verified: true}]
  """

  alias PrismaticCer.{BeneficialOwnership, Cache, Sanctions, TaxAuthority, Telemetry}
  alias PrismaticCer.Risk.Calculator
  alias PrismaticCer.Schema.VettingResult
  alias PrismaticOsintSources.Adapters.Czech.{Ares, CommercialRegister, Isir}

  require Logger

  # Czech OSINT sources

  # TACTICAL: CER Vetting Simplification - Always use comprehensive depth
  # Strategic decision: Remove standard/comprehensive distinction
  @type vetting_depth :: :comprehensive

  @type beneficial_owner :: %{
          name: String.t(),
          share: float(),
          verified: boolean(),
          nationality: String.t() | nil,
          pep: boolean()
        }

  @type legal_issue :: %{
          type: atom(),
          case_number: String.t() | nil,
          status: atom(),
          amount: Decimal.t() | nil,
          description: String.t()
        }

  @type result :: %{
          id: String.t(),
          ico: String.t(),
          company_name: String.t(),
          vetted_at: DateTime.t(),
          depth: vetting_depth(),
          risk_score: float(),
          risk_level: atom(),
          compliant: boolean(),
          review_required: boolean(),
          company_info: map(),
          beneficial_owners: [beneficial_owner()],
          financial_health: map(),
          legal_issues: [legal_issue()],
          sources_checked: [atom()],
          sources_not_checked: [atom()],
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Vets a supplier for CER compliance.

  ## Parameters

  - `ico` - Czech company identification number (8 digits)
  - `opts` - Options:
    - `:include_subsidiaries` - Include subsidiary analysis (default: false)
    - `:force_refresh` - Bypass cache (default: false)

  ## Returns

  - `{:ok, result}` - Vetting result with risk assessment
  - `{:error, reason}` - Error with reason
  """
  @spec vet_supplier(String.t(), keyword()) :: {:ok, result()} | {:error, term()}
  def vet_supplier(ico, opts \\ []) do
    # TACTICAL: Simplified vetting always uses comprehensive depth (30 seconds timeout)
    # Ignore depth parameter if provided for backward compatibility
    _ignored_depth = Keyword.get(opts, :depth, :comprehensive)
    timeout = Keyword.get(opts, :timeout, 30_000)

    run_vetting(fn -> do_vet_supplier_internal(ico, opts) end, ico, timeout)
  end

  @doc false
  # Runs one vetting (`vetting`, a zero-arity function) with timeout protection, unlinked from
  # the caller under a `Task.Supervisor` started for this call (GitLab #2120): its answer as is,
  # `{:error, {:vetting_crashed, reason}}` when it raises or exits, and on a timeout the cached
  # result marked `partial: true` or `{:error, {:timeout, message}}`. The task is shut down
  # before the answer, so no late reply or `:DOWN` reaches the caller's mailbox. It used to run
  # under a linked `Task.async/1`, so a crash took the caller down. Public for offline tests.
  @spec run_vetting((-> term()), String.t(), timeout()) :: term()
  def run_vetting(vetting, ico, timeout) do
    {:ok, supervisor} = Task.Supervisor.start_link()

    try do
      task = Task.Supervisor.async_nolink(supervisor, vetting)
      vetting_answer(Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill), ico, timeout)
    after
      Supervisor.stop(supervisor)
    end
  end

  defp vetting_answer({:ok, result}, _ico, _timeout), do: result

  defp vetting_answer({:exit, reason}, ico, _timeout) do
    Logger.error("Vetting crashed for ICO #{ico}: #{Exception.format_exit(reason)}")
    {:error, {:vetting_crashed, Exception.format_exit(reason)}}
  end

  defp vetting_answer(nil, ico, timeout) do
    Logger.error("Vetting timeout for ICO #{ico} after #{timeout}ms")

    # Try to return partial cached result if available
    case get_cached_result(ico, :comprehensive) do
      {:ok, cached} ->
        Logger.info("Returning cached result due to timeout for ICO #{ico}")
        {:ok, Map.put(cached, :partial, true)}

      :miss ->
        {:error,
         {:timeout, "Vetting process timed out after #{timeout}ms. This may be due to slow external API responses."}}
    end
  end

  # Internal implementation without timeout wrapper
  defp do_vet_supplier_internal(ico, opts) do
    start_time = System.monotonic_time(:millisecond)
    vetting_id = generate_vetting_id()
    # TACTICAL: Always use comprehensive depth
    depth = :comprehensive
    force_refresh = Keyword.get(opts, :force_refresh, false)

    Telemetry.emit_vetting_start(%{vetting_id: vetting_id, ico: ico, depth: depth})

    # Check cache first (unless force refresh)
    cached_result =
      if !force_refresh do
        case get_cached_result(ico, depth) do
          {:ok, cached} ->
            Logger.debug("Vetting cache hit for ICO: #{ico}")
            duration = System.monotonic_time(:millisecond) - start_time
            metadata = %{vetting_id: vetting_id, risk_level: cached.risk_level, cached: true}
            Telemetry.emit_vetting_stop(duration, metadata)
            {:ok, cached}

          :miss ->
            nil
        end
      end

    # Return cached result if found, otherwise continue with vetting
    cached_result || perform_vetting(ico, vetting_id, depth, start_time, opts)
  end

  defp perform_vetting(ico, vetting_id, depth, start_time, _opts) do
    with {:ok, sanitized_ico} <- validate_ico(ico),
         {:ok, company_info} <- fetch_company_info(sanitized_ico),
         {:ok, vetting_data} <- gather_vetting_data(sanitized_ico, company_info, depth),
         {:ok, risk_assessment} <- calculate_risk(vetting_data, depth) do
      result = build_result(vetting_id, sanitized_ico, company_info, vetting_data, risk_assessment, depth)

      # Cache result by ICO/depth and by ID for retrieval
      Cache.put(:cer_vetting, "vetting:#{sanitized_ico}:#{depth}", result)
      Cache.put(:cer_vetting, "id:#{result.id}", result)

      # Save to PostgreSQL for persistence
      save_to_database(result)

      duration = System.monotonic_time(:millisecond) - start_time
      Telemetry.emit_vetting_stop(duration, %{vetting_id: vetting_id, risk_level: result.risk_level})

      Logger.info(
        "Vetting completed for ICO #{sanitized_ico}: risk_level=#{result.risk_level}, issues=#{length(result.legal_issues)}"
      )

      {:ok, result}
    else
      {:error, reason} = error ->
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.error("Vetting failed for ICO #{ico}: #{inspect(reason)}, duration=#{duration}ms")
        error
    end
  end

  @doc """
  Performs batch vetting for multiple suppliers.

  Uses Flow for parallel processing.
  """
  @spec batch_vet([String.t()], keyword()) :: {:ok, [result()]} | {:error, term()}
  def batch_vet(icos, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, 10)
    # TACTICAL: Always use comprehensive depth
    depth = :comprehensive

    results =
      icos
      |> Flow.from_enumerable(max_demand: max_concurrency, stages: max_concurrency)
      |> Flow.map(fn ico ->
        case vet_supplier(ico, depth: depth) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, ico, reason}
        end
      end)
      |> Enum.to_list()

    successful = Enum.filter(results, &match?({:ok, _}, &1)) |> Enum.map(&elem(&1, 1))
    failed = Enum.filter(results, &match?({:error, _, _}, &1))

    if !Enum.empty?(failed) do
      Logger.warning("Batch vetting: #{length(successful)} successful, #{length(failed)} failed")
    end

    {:ok, successful}
  end

  @doc """
  Gets a cached vetting result if available.
  """
  @spec get_cached_result(String.t(), vetting_depth()) :: {:ok, result()} | :miss
  def get_cached_result(ico, _depth \\ :comprehensive) do
    # TACTICAL: Always use comprehensive depth for cache keys
    Cache.get(:cer_vetting, "vetting:#{ico}:comprehensive")
  end

  @doc """
  Gets a vetting result by ID.

  First checks ETS cache, then falls back to PostgreSQL if not found.
  This ensures historical vettings remain accessible even if cache expires.

  Returns `{:ok, result}` if found, `{:error, :not_found}` otherwise.
  """
  @spec get_vetting_by_id(String.t()) :: {:ok, result()} | {:error, :not_found}
  def get_vetting_by_id(id) when is_binary(id) do
    # First check cache for fast access
    case Cache.get(:cer_vetting, "id:#{id}") do
      {:ok, result} ->
        {:ok, result}

      :miss ->
        # Fallback to PostgreSQL for historical data with timeout protection
        try do
          # Use Task.async with longer timeout for comprehensive vetting data
          # Increase from 5s to 15s to handle large vetting results
          task = Task.async(fn -> VettingResult.get(id) end)

          case Task.await(task, 15_000) do
            nil ->
              {:error, :not_found}

            record ->
              # Convert to result format
              result = VettingResult.to_result(record)

              # Optionally re-cache for future lookups (6 hour TTL)
              Cache.put(:cer_vetting, "id:#{id}", result, ttl: to_timeout(hour: 6))

              {:ok, result}
          end
        rescue
          e ->
            Logger.error("Error loading vetting #{id}: #{inspect(e)}")
            {:error, :database_error}
        catch
          :exit, {:timeout, _} ->
            Logger.warning("Timeout loading vetting #{id}")
            {:error, :timeout}
        end
    end
  end

  @doc """
  Lists recent vetting results from the database.

  ## Options

  - `:limit` - Maximum number of results to return (default: 20)
  - `:ico` - Filter by ICO (optional)

  ## Returns

  List of vetting results sorted by date (newest first).
  """
  @spec list_recent_vettings(keyword()) :: [result()]
  def list_recent_vettings(opts \\ []) do
    VettingResult.list_recent(opts)
    |> Enum.map(&VettingResult.to_result/1)
  end

  # Save vetting result to PostgreSQL
  defp save_to_database(result) do
    attrs = VettingResult.from_result(result)

    case VettingResult.save(attrs) do
      {:ok, _record} ->
        Logger.debug("Vetting result saved to database: #{result.id}")
        :ok

      {:error, changeset} ->
        Logger.warning("Failed to save vetting result to database: #{inspect(changeset.errors)}")
        :error
    end
  end

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp validate_ico(ico) when is_binary(ico) do
    sanitized = String.replace(ico, ~r/\D/, "")

    if String.length(sanitized) == 8 do
      {:ok, sanitized}
    else
      {:error, :invalid_ico}
    end
  end

  defp validate_ico(_), do: {:error, :invalid_ico}

  # ============================================================================
  # Private Functions - Data Fetching
  # ============================================================================

  defp fetch_company_info(ico) do
    case Ares.get_by_ico(ico) do
      {:ok, company} ->
        {:ok, company}

      {:error, :not_found} ->
        # Try Commercial Register as fallback
        case CommercialRegister.get_details(ico) do
          {:ok, company} -> {:ok, normalize_or_company(company)}
          {:error, reason} -> {:error, {:company_not_found, reason}}
        end

      {:error, reason} ->
        {:error, {:ares_error, reason}}
    end
  end

  defp normalize_or_company(company) do
    %{
      ico: company.ico,
      name: company.company_name,
      legal_form: company.legal_form,
      address: %{
        full_address: company.registered_office
      },
      status: company.status,
      registration_date: company.registration_date,
      statutory_representatives: get_in(company, [:statutory_body, :executives]) || [],
      share_capital: company.share_capital
    }
  end

  # The lookups `gather_vetting_data/3` runs, in gathering order, each with the sources it
  # reads (GitLab #2105). `lookups_for_depth/1` picks the lookups of a depth; the gathering,
  # `sources_for_depth/1` and `sources_not_checked/2` all derive from it, so a source is
  # judged unread only when the requested depth consults it. ARES is read by
  # `fetch_company_info/1` before any lookup, at every depth.
  @lookup_sources [
    insolvency: [:isir],
    legal_status: [],
    court_cases: [:court_cases],
    executions: [:executors],
    beneficial_owners: [],
    # UBO Intelligence for akciová společnost (joint-stock companies); criminal records from
    # Hlídač státu
    ubo_intelligence: [:hlidac_statu],
    # ARCHER SUPREME v2.0: Sanctions and tax compliance integration
    sanctions: [:eu_sanctions, :ofac_sanctions, :un_sanctions],
    tax_compliance: [:tax_authority_unreliable_payer],
    # ARCHER SUPREME v6.1: Always fetch Commercial Register for court ruling data
    commercial_register: [:commercial_register],
    financial_health: [],
    subsidiaries: []
  ]

  # Every source a vetting can read, in the order `sources_checked` and
  # `sources_not_checked` list them. Subsidiaries (`analyze_subsidiaries/1` is a constant) and
  # financial statements (nothing fetches them) are not sources.
  @source_order [
    :ares,
    :isir,
    :commercial_register,
    :court_cases,
    :executors,
    :eu_sanctions,
    :ofac_sanctions,
    :un_sanctions,
    :tax_authority_unreliable_payer,
    :hlidac_statu,
    # Lookups that read no source of their own; listed only when they did not answer.
    :legal_status,
    :beneficial_owners,
    :financial_health,
    :subsidiaries
  ]

  # The lookups that feed the score without a source of their own (`@lookup_sources` lists
  # none for them). `sources_for_depth/1` never names them, so they are never in
  # `sources_checked`; one that did not answer is in `sources_not_checked` (GitLab #2120).
  @score_only_lookups [:legal_status, :beneficial_owners, :financial_health, :subsidiaries]

  @doc false
  # The lookups a vetting of `depth` runs. TACTICAL: every depth runs every lookup
  # (`vet_supplier/2` also forces `:comprehensive`), so `:basic` and `:standard` consult the
  # same sources as `:comprehensive`. Narrow a depth here, and only here: the gathering and
  # the unread-source judgement follow. Public for offline tests.
  @spec lookups_for_depth(atom()) :: [atom()]
  def lookups_for_depth(_depth), do: Keyword.keys(@lookup_sources)

  # One shared timeout for every lookup of a vetting.
  @lookup_timeout 15_000

  defp gather_vetting_data(ico, company_info, depth) do
    data =
      depth
      |> lookups_for_depth()
      |> Enum.map(fn lookup -> {lookup, fn -> run_lookup(lookup, ico, company_info) end} end)
      |> run_lookups(@lookup_timeout)
      |> Map.put(:company_info, company_info)

    {:ok, data}
  end

  @doc false
  # Runs the vetting lookups concurrently under a `Task.Supervisor` started for this call,
  # unlinked from the caller (`async_nolink/2`), with one shared `timeout`, and answers the
  # lookups that answered, keyed by lookup (`answered_tasks/1`). A lookup that raises, exits
  # or does not answer in time is left out, so `sources_not_checked/2` lists its sources
  # (GitLab #2120). Under the linked `Task.async/1` it replaced, one raising adapter took the
  # whole vetting down. Public for offline tests.
  @spec run_lookups([{atom(), (-> term())}], timeout()) :: map()
  def run_lookups(lookups, timeout) do
    {:ok, supervisor} = Task.Supervisor.start_link()

    try do
      lookups
      |> Enum.map(fn {lookup, fun} ->
        Task.Supervisor.async_nolink(supervisor, fn -> {lookup, fun.()} end)
      end)
      |> Task.yield_many(timeout)
      |> answered_tasks()
    after
      Supervisor.stop(supervisor)
    end
  end

  defp run_lookup(:insolvency, ico, _company_info), do: check_insolvency(ico)
  defp run_lookup(:legal_status, _ico, company_info), do: check_legal_status(company_info)
  defp run_lookup(:court_cases, ico, _company_info), do: check_court_cases(ico)
  defp run_lookup(:executions, ico, _company_info), do: check_executions(ico)

  defp run_lookup(:beneficial_owners, ico, company_info),
    do: analyze_beneficial_owners(company_info, ico, :comprehensive)

  defp run_lookup(:ubo_intelligence, ico, company_info),
    do: PrismaticCer.UboIntelligence.analyze_ubo_intelligence(ico, company_info)

  defp run_lookup(:sanctions, ico, company_info), do: check_sanctions(ico, company_info)
  defp run_lookup(:tax_compliance, ico, _company_info), do: check_tax_compliance(ico)
  defp run_lookup(:commercial_register, ico, _company_info), do: fetch_commercial_register_data(ico)
  defp run_lookup(:financial_health, _ico, company_info), do: analyze_financial_health(company_info)
  defp run_lookup(:subsidiaries, ico, _company_info), do: analyze_subsidiaries(ico)

  @doc false
  # The answers of the vetting lookups that finished in time, keyed by lookup. A lookup that
  # did not answer is shut down and left out, so its key is absent and
  # `sources_not_checked/1` lists it (GitLab #2105). It used to be kept as a bare
  # `{:error, :timeout}`, which the reject meant to drop it never matched, so `Map.new/1`
  # added a spurious `:error` key. Public for offline tests.
  @spec answered_tasks([{Task.t(), {:ok, {atom(), term()}} | {:exit, term()} | nil}]) :: map()
  def answered_tasks(yielded) do
    yielded
    |> Enum.flat_map(fn
      {_task, {:ok, {key, value}}} ->
        [{key, value}]

      # A lookup that raised or exited (`run_lookups/2` runs them unlinked): not checked.
      {_task, {:exit, reason}} ->
        Logger.warning("Vetting lookup exited: #{inspect(reason)}")
        []

      {task, nil} ->
        Task.shutdown(task, :brutal_kill)
        Logger.warning("Task timed out during vetting data gathering")
        []
    end)
    |> Map.new()
  end

  # ============================================================================
  # ARCHER SUPREME: Sanctions Screening Integration (v2.0)
  # ============================================================================

  defp check_sanctions(ico, company_info) do
    company_name = company_info.name

    # Sanctions.screen_entity always returns {:ok, result}
    # Error handling is internal - errors are captured in metadata.errors
    {:ok, result} = Sanctions.screen_entity(ico, :company, name: company_name)

    %{
      has_sanctions_hit: result.hit,
      confidence: result.confidence,
      matches: result.matches,
      requires_review: result.requires_manual_review,
      sources_checked: result.sources_checked,
      screening_date: result.screening_date,
      errors: Map.get(result.metadata, :errors, [])
    }
  rescue
    e ->
      Logger.warning("Sanctions screening exception for ICO #{ico}: #{inspect(e)}")

      %{
        has_sanctions_hit: false,
        confidence: :unknown,
        matches: [],
        requires_review: true,
        sources_checked: [],
        screening_date: DateTime.utc_now() |> DateTime.truncate(:second),
        error: e
      }
  end

  # ============================================================================
  # ARCHER SUPREME: Tax Authority Compliance Integration (v2.0)
  # ============================================================================

  defp check_tax_compliance(ico) do
    result = TaxAuthority.check_unreliable_payer(ico)

    with {:error, reason} <- result do
      Logger.warning("Tax compliance check failed for ICO #{ico}: #{inspect(reason)}")
    end

    tax_compliance_from_result(result)
  end

  @doc false
  # The `:tax_compliance` lookup value for a `TaxAuthority.check_unreliable_payer/2` answer. A
  # read register gives its `status` (`:listed` or `:not_listed`) and no `:error` key; an error
  # gives `status: :unknown` and `error:`, so `sources_not_checked/2` lists the register as not
  # checked (GitLab #2105). Public for offline tests.
  @spec tax_compliance_from_result({:ok, map()} | {:error, term()}) :: map()
  def tax_compliance_from_result({:ok, result}) do
    %{
      is_unreliable_payer: result.is_unreliable,
      status: result.status,
      listing_date: result.listing_date,
      reason_code: result.reason_code,
      checked_at: result.checked_at,
      source: result.source
    }
  end

  def tax_compliance_from_result({:error, reason}) do
    %{
      is_unreliable_payer: false,
      status: :unknown,
      listing_date: nil,
      reason_code: nil,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second),
      error: reason
    }
  end

  defp check_insolvency(ico) do
    case Isir.search_by_ico(ico) do
      {:ok, []} ->
        %{has_insolvency: false, proceedings: []}

      {:ok, proceedings} ->
        %{
          has_insolvency: true,
          proceedings:
            Enum.map(proceedings, fn p ->
              %{
                case_number: p.data.case_number,
                type: p.data.proceeding_type,
                status: p.data.status,
                filing_date: p.data.filing_date
              }
            end)
        }

      {:error, _} ->
        %{has_insolvency: false, proceedings: [], error: true}
    end
  end

  defp check_legal_status(company_info) do
    status = company_info.status
    name = company_info.name || ""

    # Detect various inactive/problematic states
    is_in_liquidation = detect_liquidation(name, status)
    is_active = determine_active_status(status, is_in_liquidation)

    %{
      active: is_active,
      in_liquidation: is_in_liquidation,
      status: status,
      legal_form: company_info.legal_form,
      registration_date: company_info.registration_date
    }
  end

  # Detect liquidation from company name or status field
  defp detect_liquidation(name, status) when is_binary(name) or is_binary(status) do
    name_lower = String.downcase(name || "")
    status_lower = String.downcase(to_string(status) || "")

    # Check for liquidation indicators in name or status
    liquidation_patterns = ["v likvidaci", "likvidace", "in liquidation", "liquidation"]

    Enum.any?(liquidation_patterns, fn pattern ->
      String.contains?(name_lower, pattern) or String.contains?(status_lower, pattern)
    end)
  end

  defp detect_liquidation(_, _), do: false

  # Determine if company is truly active
  # Handles multiple status formats: Czech with/without diacritics, English, case variations
  # nil, empty, or unknown status should be treated as inactive (conservative approach)
  defp determine_active_status(status, in_liquidation) do
    cond do
      in_liquidation -> false
      active_status?(status) -> true
      # All other cases (nil, unknown, empty, etc.) are NOT considered active
      true -> false
    end
  end

  # Normalize and check if status indicates active company
  # Handles: "AKTIVNI" (no accent), "AKTIVNÍ" (with accent), "active", "Active", "ACTIVE"
  # This fixes false-positive inactive status bug (VET-20251204-502347)
  defp active_status?(nil), do: false
  defp active_status?(status) when is_atom(status), do: active_status?(Atom.to_string(status))

  defp active_status?(status) when is_binary(status) do
    normalized =
      status
      |> String.trim()
      |> String.downcase()
      |> normalize_czech_diacritics()

    normalized in ["aktivni", "active"]
  end

  defp active_status?(_), do: false

  # Normalize Czech diacritics to ASCII equivalents
  # Specifically handles: Í -> i, í -> i (common in "AKTIVNÍ")
  defp normalize_czech_diacritics(str) do
    str
    |> String.replace(~r/[íÍ]/, "i")
    |> String.replace(~r/[áÁ]/, "a")
    |> String.replace(~r/[éÉ]/, "e")
    |> String.replace(~r/[ýÝ]/, "y")
    |> String.replace(~r/[óÓ]/, "o")
    |> String.replace(~r/[úÚůŮ]/, "u")
    |> String.replace(~r/[čČ]/, "c")
    |> String.replace(~r/[řŘ]/, "r")
    |> String.replace(~r/[šŠ]/, "s")
    |> String.replace(~r/[žŽ]/, "z")
    |> String.replace(~r/[ňŇ]/, "n")
    |> String.replace(~r/[ťŤ]/, "t")
    |> String.replace(~r/[ďĎ]/, "d")
    |> String.replace(~r/[ěĚ]/, "e")
  end

  # The adapters are searched by company name, or by the IČO when ARES gives no name.
  defp check_court_cases(ico) do
    ico
    |> court_search_term()
    |> PrismaticOsintSources.Adapters.Czech.CourtCases.search(case_type: :civil)
    |> court_cases_from_result()
    |> log_unchecked(:court_cases, ico)
  end

  defp check_executions(ico) do
    ico
    |> court_search_term()
    |> PrismaticOsintSources.Adapters.Czech.Executors.search_debtor()
    |> executions_from_result()
    |> log_unchecked(:executors, ico)
  end

  defp court_search_term(ico) do
    case get_company_name_by_ico(ico) do
      {:ok, company_name} -> company_name
      {:error, _reason} -> ico
    end
  end

  defp log_unchecked(%{checked: false, error: reason} = data, source, ico) do
    Logger.warning("#{source} not checked for ICO #{ico}: #{inspect(reason)}")
    data
  end

  defp log_unchecked(data, _source, _ico), do: data

  @doc false
  # Maps a court-cases adapter answer into vetting data (GitLab #2105). An adapter error is a
  # source that was **not checked**: `checked: false`, `total: nil`, never `total: 0`, which
  # would read as "no court cases". Public for offline tests. Every reader of these totals is
  # in this module and survives `nil` (`nil > 5` is true in term order): the risk scorers
  # match `checked: false` and non-integer totals first; the priority triggers and
  # `has_multiple_critical_issues?/1` read `total || 0`. No other module reads them:
  # `build_result/6` does not carry these maps, only `legal_issues`, the risk factors,
  # `compliant` and `sources_checked`/`sources_not_checked`.
  @spec court_cases_from_result({:ok, [map()]} | {:error, term()}) :: map()
  def court_cases_from_result({:ok, cases}) when is_list(cases) do
    formatted_cases = Enum.map(cases, &format_court_case/1)
    %{cases: formatted_cases, total: length(formatted_cases), checked: true}
  end

  def court_cases_from_result({:error, reason}) do
    %{cases: [], total: nil, checked: false, error: reason}
  end

  @doc false
  # Maps an enforcement adapter answer into vetting data (GitLab #2105). An adapter error is
  # a source that was **not checked**: `checked: false`, `total: nil`, never `total: 0`.
  # Public for offline tests.
  @spec executions_from_result({:ok, [map()]} | {:error, term()}) :: map()
  def executions_from_result({:ok, executions}) when is_list(executions) do
    formatted_executions = Enum.map(executions, &format_execution/1)
    %{executions: formatted_executions, total: length(formatted_executions), checked: true}
  end

  def executions_from_result({:error, reason}) do
    %{executions: [], total: nil, checked: false, error: reason}
  end

  defp format_court_case(case_data) do
    %{
      case_number:
        get_in(case_data, [:data, :case_number]) || Map.get(case_data, :source_id) ||
          "Unknown",
      court: get_in(case_data, [:data, :court]) || "Unknown",
      type: get_in(case_data, [:data, :case_type]) || "civil",
      status: get_in(case_data, [:data, :status]) || "Unknown",
      parties: get_in(case_data, [:data, :parties]) || [],
      severity: determine_case_severity(%{type: get_in(case_data, [:data, :case_type])})
    }
  end

  defp format_execution(exec_data) do
    %{
      execution_number:
        get_in(exec_data, [:data, :proceeding_number]) || Map.get(exec_data, :source_id) ||
          "Unknown",
      executor: get_in(exec_data, [:data, :executor]) || "Unknown",
      status: get_in(exec_data, [:data, :status]) || "Unknown",
      amount: get_in(exec_data, [:data, :amount_owed]),
      type: get_in(exec_data, [:data, :proceeding_type]) || "execution",
      severity: determine_execution_severity(%{amount: get_in(exec_data, [:data, :amount_owed])})
    }
  end

  defp determine_case_severity(case_data) do
    case Map.get(case_data, :type) do
      type when type in ["Criminal", "Trestní", "criminal"] -> :high
      type when type in ["Civil", "Občanské", "civil"] -> :medium
      type when type in ["Administrative", "Správní", "administrative"] -> :low
      _ -> :medium
    end
  end

  defp determine_execution_severity(exec_data) do
    amount =
      case Map.get(exec_data, :amount) do
        amount when is_number(amount) ->
          amount

        amount_str when is_binary(amount_str) ->
          case Regex.run(~r/(\d+)/, String.replace(amount_str, ~r/\s/, "")) do
            [_, num_str] -> String.to_integer(num_str)
            _ -> 0
          end

        _ ->
          0
      end

    cond do
      amount >= 1_000_000 -> :critical
      amount >= 500_000 -> :high
      amount >= 100_000 -> :medium
      amount > 0 -> :low
      true -> :minimal
    end
  end

  defp get_company_name_by_ico(ico) do
    # Try to get company name from ARES registry first
    case PrismaticOsintSources.Adapters.Czech.Ares.get_by_ico(ico) do
      {:ok, company_info} ->
        # Extract company name from the ARES response structure
        company_name =
          get_in(company_info, [:data, :name]) ||
            get_in(company_info, [:data, :legal_name]) ||
            get_in(company_info, [:data, :obchodni_firma]) ||
            Map.get(company_info, :title) ||
            Map.get(company_info, :name)

        if company_name, do: {:ok, company_name}, else: {:error, :no_name}

      {:error, _reason} ->
        {:error, :ares_failed}
    end
  end

  defp analyze_beneficial_owners(company_info, ico, _depth) do
    # TACTICAL: Always assess nominee risk (comprehensive behavior)
    assess_nominee_risk = true

    # Try multi-source ownership verification first
    case BeneficialOwnership.verify(ico, timeout: 10_000, assess_nominee_risk: assess_nominee_risk) do
      {:ok, ownership_result} ->
        # Multi-source verification succeeded
        ownership_result

      {:error, _reason} ->
        # Fall back to legacy ARES-only analysis
        analyze_beneficial_owners_legacy(company_info)
    end
  end

  defp analyze_beneficial_owners_legacy(company_info) do
    # Extract beneficial owners from statutory representatives (legacy method)
    reps = Map.get(company_info, :statutory_representatives, [])

    owners =
      Enum.map(reps, fn rep ->
        %{
          name: extract_name(rep),
          # Changed from :share to :ownership_percentage for consistency
          ownership_percentage: nil,
          role: nil,
          verified: false,
          nationality: nil,
          pep: false,
          # Legacy method uses ARES
          sources: [:ares],
          # Single source = low confidence
          confidence: :low
        }
      end)

    # Return structure compatible with BeneficialOwnership.verify/2 result
    %{
      # New structure for consistency
      beneficial_owners: owners,
      # Legacy structure for test compatibility
      owners: owners,
      verified: false,
      verification_sources: [:ares],
      # :low = 0.3
      confidence: 0.3,
      fetched_at: DateTime.utc_now(),
      # No caching for legacy results
      cache_ttl: 0,
      metadata: %{
        source: :legacy_ares,
        fallback_reason: "Multi-source verification failed"
      }
    }
  end

  defp extract_name(rep) when is_binary(rep), do: rep
  defp extract_name(%{name: name}), do: name
  defp extract_name(_), do: "Unknown"

  defp analyze_financial_health(company_info) do
    share_capital = Map.get(company_info, :share_capital)

    capital_amount =
      case share_capital do
        %{amount: amount} when is_number(amount) -> amount
        %Decimal{} = d -> Decimal.to_float(d)
        _ -> 0
      end

    %{
      share_capital: capital_amount,
      capital_adequate: capital_amount >= 200_000,
      financial_statements_available: false,
      profitability: nil
    }
  end

  defp analyze_subsidiaries(_ico) do
    # Subsidiary analysis would require additional ARES queries
    %{subsidiaries: [], total: 0}
  end

  # ============================================================================
  # Private Functions - Risk Calculation
  # ============================================================================

  @doc false
  # Public for offline tests (GitLab #2105). A source that `depth` consults and that was not
  # checked makes the result `compliant: false` and `review_required: true` whatever the
  # score: an unread source is not a clean one. A source `depth` does not consult is out of
  # scope and does not affect compliance (`sources_not_checked/2`).
  @spec calculate_risk(map(), atom()) :: {:ok, map()}
  def calculate_risk(vetting_data, depth) do
    legal_issues = extract_legal_issues(vetting_data)
    sources_not_checked = sources_not_checked(vetting_data, depth)

    # Calculate risk factors
    # Map.get: a lookup that timed out has no key (answered_tasks/1); it is not checked,
    # and must not raise KeyError here.
    insolvency_risk = calculate_insolvency_risk(Map.get(vetting_data, :insolvency))
    legal_status_risk = calculate_legal_status_risk(Map.get(vetting_data, :legal_status))
    court_case_risk = calculate_court_case_risk(Map.get(vetting_data, :court_cases))
    execution_risk = calculate_execution_risk(Map.get(vetting_data, :executions))

    ownership_risk =
      calculate_ownership_risk(
        Map.get(vetting_data, :beneficial_owners),
        Map.get(vetting_data, :company_info)
      )

    financial_risk = calculate_financial_risk(Map.get(vetting_data, :financial_health))

    # ARCHER SUPREME v2.0: Sanctions and tax compliance risk factors
    sanctions_risk = calculate_sanctions_risk(Map.get(vetting_data, :sanctions))
    tax_compliance_risk = calculate_tax_compliance_risk(Map.get(vetting_data, :tax_compliance))

    # ARCHER SUPREME REDESIGN: Priority-based risk calculation
    # Certain company statuses AUTOMATICALLY trigger minimum risk levels

    # Priority 1: CRITICAL risk conditions (score >= 0.85) - CANNOT BE OVERRIDDEN
    critical_conditions = [
      # Company in liquidation
      {get_in(vetting_data, [:legal_status, :in_liquidation]) == true, 0.90, "Company in liquidation"},
      # Active insolvency proceedings
      {insolvency_risk >= 1.0, 0.85, "Active insolvency proceedings"},
      # Multiple critical legal issues (bankruptcy + executions + court cases)
      {has_multiple_critical_issues?(vetting_data), 0.88, "Multiple critical legal issues"},
      # ARCHER SUPREME v2.0: Sanctions hit (ABSOLUTE CRITICAL)
      {get_in(vetting_data, [:sanctions, :has_sanctions_hit]) == true and
         get_in(vetting_data, [:sanctions, :confidence]) in [:high, :medium], 0.95, "Sanctions list match detected"},
      # Criminal conviction from Hlídač státu (CRITICAL - disqualifies from public contracts)
      {has_criminal_conviction?(vetting_data), 0.92, "Criminal conviction on record - public procurement ban"}
    ]

    # Priority 2: HIGH risk conditions (score >= 0.7) - SERIOUS CONCERNS
    high_risk_conditions = [
      # Company not actively registered
      {not_active_and_not_in_liquidation?(vetting_data), 0.75, "Inactive registration status"},
      # Recent insolvency (completed within timeframe)
      {insolvency_risk >= 0.5 and insolvency_risk < 1.0, 0.70, "Recent insolvency proceedings"},
      # Multiple court cases (significant legal exposure)
      {(get_in(vetting_data, [:court_cases, :total]) || 0) > 5, 0.72, "Multiple court cases"},
      # Multiple executions (financial distress pattern)
      {(get_in(vetting_data, [:executions, :total]) || 0) > 3, 0.73, "Multiple execution proceedings"},
      # ARCHER SUPREME v2.0: Tax unreliable payer (HIGH risk for CER compliance)
      {get_in(vetting_data, [:tax_compliance, :is_unreliable_payer]) == true, 0.78,
       "Listed as unreliable VAT payer by Tax Authority"},
      # ARCHER SUPREME v2.0: Court-imposed business restrictions (10-year subsidy ban etc.)
      {has_court_imposed_restrictions?(vetting_data), 0.70, "Court-imposed business restrictions detected"},
      # ARCHER SUPREME v2.0: Cannot receive public funds/contracts
      {cannot_receive_public_funds?(vetting_data), 0.75, "Prohibited from public contracts/subsidies"},
      # ARCHER SUPREME v2.0: Criminal court rulings on record
      {has_criminal_court_ruling?(vetting_data), 0.78, "Criminal court proceedings on record"},
      # ARCHER SUPREME v6.1: Commercial Register court rulings (subsidy ban, business restrictions)
      {has_commercial_register_court_ruling?(vetting_data), 0.75, "Court ruling recorded in Commercial Register"},
      # ARCHER SUPREME v2.0: Potential sanctions match requiring review
      {get_in(vetting_data, [:sanctions, :requires_review]) == true and
         get_in(vetting_data, [:sanctions, :has_sanctions_hit]) != true, 0.65,
       "Potential sanctions match requires manual review"}
    ]

    # TACTICAL: Always use comprehensive weights
    # ARCHER SUPREME v2.0: Updated weights to include sanctions and tax compliance
    weights = %{
      insolvency: 0.18,
      legal_status: 0.12,
      court_cases: 0.10,
      executions: 0.10,
      ownership: 0.10,
      financial: 0.08,
      subsidiaries: 0.07,
      # HIGH weight - international compliance critical
      sanctions: 0.15,
      # MEDIUM-HIGH weight - comprehensive check
      tax_compliance: 0.10
    }

    base_risk_score =
      [
        insolvency_risk * Map.get(weights, :insolvency, 0),
        legal_status_risk * Map.get(weights, :legal_status, 0),
        court_case_risk * Map.get(weights, :court_cases, 0),
        execution_risk * Map.get(weights, :executions, 0),
        ownership_risk * Map.get(weights, :ownership, 0),
        financial_risk * Map.get(weights, :financial, 0),
        sanctions_risk * Map.get(weights, :sanctions, 0),
        tax_compliance_risk * Map.get(weights, :tax_compliance, 0)
      ]
      |> Enum.sum()
      |> min(1.0)

    # ARCHER SUPREME: Apply priority-based risk calculation
    # Find highest applicable risk floor from critical conditions
    critical_floor =
      critical_conditions
      |> Enum.filter(fn {condition, _score, _reason} -> condition end)
      |> Enum.map(fn {_condition, score, _reason} -> score end)
      |> case do
        [] -> 0.0
        scores -> Enum.max(scores)
      end

    # Find highest applicable risk floor from high risk conditions
    high_risk_floor =
      high_risk_conditions
      |> Enum.filter(fn {condition, _score, _reason} -> condition end)
      |> Enum.map(fn {_condition, score, _reason} -> score end)
      |> case do
        [] -> 0.0
        scores -> Enum.max(scores)
      end

    # Final score is the maximum of: base weighted score, critical floor, high risk floor
    risk_score = max(base_risk_score, max(critical_floor, high_risk_floor))

    # Capture which priority conditions were triggered (for audit trail)
    triggered_critical = Enum.filter(critical_conditions, fn {condition, _score, _reason} -> condition end)
    triggered_high_risk = Enum.filter(high_risk_conditions, fn {condition, _score, _reason} -> condition end)

    risk_level = Calculator.score_to_level(risk_score)
    review_required = sources_not_checked != []
    compliant = risk_level in [:minimal, :low, :medium] and not review_required

    {:ok,
     %{
       score: risk_score,
       level: risk_level,
       compliant: compliant,
       review_required: review_required,
       sources_not_checked: sources_not_checked,
       sources_not_consulted: sources_not_consulted(vetting_data, depth),
       legal_issues: legal_issues,
       factors: %{
         insolvency: insolvency_risk,
         legal_status: legal_status_risk,
         court_cases: court_case_risk,
         executions: execution_risk,
         ownership: ownership_risk,
         financial: financial_risk,
         # ARCHER SUPREME v2.0: Sanctions and tax compliance factors
         sanctions: sanctions_risk,
         tax_compliance: tax_compliance_risk
       },
       # ARCHER SUPREME: Track which priority conditions triggered elevated risk
       priority_triggers: %{
         critical: Enum.map(triggered_critical, fn {_condition, score, reason} -> %{score: score, reason: reason} end),
         high_risk:
           Enum.map(triggered_high_risk, fn {_condition, score, reason} -> %{score: score, reason: reason} end),
         base_score: base_risk_score,
         final_score: risk_score,
         override_applied: risk_score > base_risk_score
       }
     }}
  end

  defp calculate_insolvency_risk(%{has_insolvency: true, proceedings: proceedings}) do
    active_count = Enum.count(proceedings, &(&1.status in ["active", "AKTIVNI", :active]))

    cond do
      active_count > 0 -> 1.0
      not Enum.empty?(proceedings) -> 0.5
      true -> 0.0
    end
  end

  defp calculate_insolvency_risk(_), do: 0.0

  # Company in liquidation is CRITICAL risk (1.0)
  defp calculate_legal_status_risk(%{in_liquidation: true}), do: 1.0
  # Company not active (but not in liquidation) is high risk (0.8)
  defp calculate_legal_status_risk(%{active: false}), do: 0.8
  # Active company has no legal status risk
  defp calculate_legal_status_risk(_), do: 0.0

  # A source that was not checked carries `total: nil`, and `nil > 5` is true in Erlang term
  # order: without these clauses an unread source would score as many cases.
  defp calculate_court_case_risk(%{checked: false}), do: 0.0
  defp calculate_court_case_risk(%{total: total}) when not is_integer(total), do: 0.0
  defp calculate_court_case_risk(%{total: total}) when total > 5, do: 0.6
  defp calculate_court_case_risk(%{total: total}) when total > 2, do: 0.3
  defp calculate_court_case_risk(%{total: total}) when total > 0, do: 0.1
  defp calculate_court_case_risk(_), do: 0.0

  defp calculate_execution_risk(%{checked: false}), do: 0.0
  defp calculate_execution_risk(%{total: total}) when not is_integer(total), do: 0.0
  defp calculate_execution_risk(%{total: total}) when total > 2, do: 0.8
  defp calculate_execution_risk(%{total: total}) when total > 0, do: 0.4
  defp calculate_execution_risk(_), do: 0.0

  # ARCHER SUPREME v6.0: Enhanced ownership risk calculation with legal form analysis
  # Priority 1: Check for beneficial owner individual risk assessments (addresses HOPAX case)
  defp calculate_ownership_risk(%{nominee_risk_assessment: %{owners: owners}} = ownership_data, company_info)
       when is_list(owners) do
    # Find the highest individual owner risk score
    max_owner_risk =
      owners
      |> Enum.map(fn owner -> Map.get(owner, "risk_score", 0.0) end)
      |> Enum.max(fn -> 0.0 end)

    # Use the highest individual risk score, but respect verification status
    base_verification_risk = calculate_basic_ownership_risk(ownership_data)
    base_risk = max(max_owner_risk, base_verification_risk)

    # Apply legal form penalty (a.s. = +0.35, s.r.o. = +0.0, etc.)
    legal_form_penalty = calculate_legal_form_risk(company_info)
    base_risk + legal_form_penalty
  end

  # Priority 2: Fall back to basic verification logic with legal form penalty
  defp calculate_ownership_risk(ownership_data, company_info) do
    base_risk = calculate_basic_ownership_risk(ownership_data)
    legal_form_penalty = calculate_legal_form_risk(company_info)
    base_risk + legal_form_penalty
  end

  # Helper function for basic ownership risk calculation
  defp calculate_basic_ownership_risk(%{verified: true}), do: 0.0
  defp calculate_basic_ownership_risk(%{verified: false}), do: 0.2
  defp calculate_basic_ownership_risk(_), do: 0.0

  # NEW: Calculate risk based on legal form and UBO transparency
  defp calculate_legal_form_risk(company_info) when is_map(company_info) do
    {_transparency, risk_penalty, _requires_disclosure} =
      PrismaticCer.LegalForms.analyze_legal_form(company_info)

    risk_penalty
  end

  defp calculate_legal_form_risk(_), do: 0.0

  defp calculate_financial_risk(%{capital_adequate: false}), do: 0.3
  defp calculate_financial_risk(_), do: 0.0

  # ============================================================================
  # ARCHER SUPREME v2.0: Sanctions and Tax Compliance Risk Calculation
  # ============================================================================

  # Sanctions risk: High-confidence hit is critical, medium confidence is high risk
  defp calculate_sanctions_risk(%{has_sanctions_hit: true, confidence: :high}), do: 1.0
  defp calculate_sanctions_risk(%{has_sanctions_hit: true, confidence: :medium}), do: 0.9
  defp calculate_sanctions_risk(%{has_sanctions_hit: true, confidence: :low}), do: 0.6
  defp calculate_sanctions_risk(%{requires_review: true}), do: 0.3
  defp calculate_sanctions_risk(%{confidence: :unknown}), do: 0.1
  defp calculate_sanctions_risk(_), do: 0.0

  # Tax compliance risk: Unreliable payer is significant compliance issue
  defp calculate_tax_compliance_risk(%{is_unreliable_payer: true}), do: 0.8
  defp calculate_tax_compliance_risk(%{status: :unknown}), do: 0.1
  defp calculate_tax_compliance_risk(_), do: 0.0

  defp extract_legal_issues(vetting_data) do
    insolvency_issues =
      case Map.get(vetting_data, :insolvency) do
        %{proceedings: proceedings} when is_list(proceedings) ->
          Enum.map(proceedings, fn p ->
            %{
              type: :insolvency,
              case_number: p.case_number,
              status: p.status,
              amount: nil,
              description: "Insolvency proceeding: #{p.type}"
            }
          end)

        _ ->
          []
      end

    court_issues =
      case Map.get(vetting_data, :court_cases) do
        %{cases: cases} when is_list(cases) ->
          Enum.map(cases, fn c ->
            %{
              type: :court_case,
              case_number: Map.get(c, :case_number),
              status: Map.get(c, :status),
              amount: nil,
              description: "Court case"
            }
          end)

        _ ->
          []
      end

    execution_issues =
      case Map.get(vetting_data, :executions) do
        %{executions: execs} when is_list(execs) ->
          Enum.map(execs, fn e ->
            %{
              type: :execution,
              case_number: Map.get(e, :case_number),
              status: Map.get(e, :status),
              amount: Map.get(e, :amount),
              description: "Execution proceeding"
            }
          end)

        _ ->
          []
      end

    # Add liquidation as a legal issue if detected
    liquidation_issues =
      case Map.get(vetting_data, :legal_status) do
        %{in_liquidation: true} ->
          [
            %{
              type: :liquidation,
              case_number: nil,
              status: "active",
              amount: nil,
              description: "Company is in liquidation (v likvidaci)"
            }
          ]

        _ ->
          []
      end

    # Add inactive status as a legal issue if not active and not in liquidation
    status_issues =
      case Map.get(vetting_data, :legal_status) do
        %{active: false, in_liquidation: false} ->
          [
            %{
              type: :inactive_status,
              case_number: nil,
              status: "inactive",
              amount: nil,
              description: "Company is not actively registered"
            }
          ]

        %{active: false, in_liquidation: in_liq} when is_nil(in_liq) or in_liq == false ->
          [
            %{
              type: :inactive_status,
              case_number: nil,
              status: "inactive",
              amount: nil,
              description: "Company is not actively registered"
            }
          ]

        _ ->
          []
      end

    # ARCHER SUPREME v2.0: Add sanctions issues
    sanctions_issues =
      case Map.get(vetting_data, :sanctions) do
        %{has_sanctions_hit: true, matches: [_ | _] = matches} ->
          Enum.map(matches, fn match ->
            %{
              type: :sanctions_hit,
              case_number: match.list_id,
              status: "active",
              amount: nil,
              description:
                "Sanctions match: #{match.matched_name} (#{match.sanctions_program}, #{Float.round(match.similarity_score * 100, 1)}% match)"
            }
          end)

        %{requires_review: true} ->
          [
            %{
              type: :sanctions_review_needed,
              case_number: nil,
              status: "pending_review",
              amount: nil,
              description: "Potential sanctions match requires manual review"
            }
          ]

        _ ->
          []
      end

    # ARCHER SUPREME v2.0: Add tax compliance issues
    tax_issues =
      case Map.get(vetting_data, :tax_compliance) do
        %{is_unreliable_payer: true, listing_date: date} ->
          [
            %{
              type: :unreliable_payer,
              case_number: nil,
              status: "listed",
              amount: nil,
              description:
                "Listed as unreliable VAT payer by Czech Tax Authority" <>
                  if(date, do: " (since #{Date.to_iso8601(date)})", else: "")
            }
          ]

        %{status: :unknown} ->
          [
            %{
              type: :tax_check_failed,
              case_number: nil,
              status: "verification_incomplete",
              amount: nil,
              description: "Tax Authority unreliable payer verification incomplete"
            }
          ]

        _ ->
          []
      end

    # ARCHER SUPREME v6.1: Add Commercial Register court ruling issues
    commercial_register_issues =
      case get_in(vetting_data, [:commercial_register]) do
        {:ok, %{other_facts: other_facts}} when is_binary(other_facts) and byte_size(other_facts) > 100 ->
          if has_commercial_register_court_ruling?(vetting_data) do
            [
              %{
                type: :court_ruling,
                case_number: nil,
                status: "recorded",
                amount: nil,
                description: "Court ruling recorded in Commercial Register - subsidy ban or business restrictions"
              }
            ]
          else
            []
          end

        _ ->
          []
      end

    all_issues = [
      liquidation_issues,
      status_issues,
      insolvency_issues,
      court_issues,
      execution_issues,
      sanctions_issues,
      tax_issues,
      commercial_register_issues
    ]

    List.flatten(all_issues)
  end

  # ============================================================================
  # Private Functions - Result Building
  # ============================================================================

  defp build_result(vetting_id, ico, company_info, vetting_data, risk_assessment, depth) do
    # Extract beneficial ownership data with nominee risk assessment
    ownership_data = Map.get(vetting_data, :beneficial_owners, %{})
    beneficial_owners = extract_owners(ownership_data)
    nominee_risk_assessment = extract_nominee_risk_assessment(ownership_data)

    %{
      id: vetting_id,
      ico: ico,
      company_name: company_info.name || "Unknown Company",
      vetted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      depth: depth,
      risk_score: Float.round(risk_assessment.score / 1, 3),
      risk_level: risk_assessment.level,
      compliant: risk_assessment.compliant,
      company_info: %{
        legal_form: company_info.legal_form,
        address: company_info.address,
        registration_date: company_info.registration_date,
        status: company_info.status
      },
      beneficial_owners: beneficial_owners,
      nominee_risk_assessment: nominee_risk_assessment,
      ubo_intelligence: unwrap_ubo_intelligence(Map.get(vetting_data, :ubo_intelligence)),
      financial_health: Map.get(vetting_data, :financial_health, %{}),
      legal_issues: risk_assessment.legal_issues,
      review_required: risk_assessment.review_required,
      sources_checked:
        sources_for_depth(depth) --
          (risk_assessment.sources_not_checked ++ risk_assessment.sources_not_consulted),
      sources_not_checked: risk_assessment.sources_not_checked,
      metadata: %{
        risk_factors: risk_assessment.factors,
        sources_not_checked: risk_assessment.sources_not_checked,
        sources_not_consulted: risk_assessment.sources_not_consulted,
        analysis: %{
          # Store full beneficial ownership data for tests
          beneficial_owners: ownership_data
        }
      }
    }
  end

  defp extract_owners(%{owners: owners}) when is_list(owners), do: owners
  defp extract_owners(%{beneficial_owners: owners}) when is_list(owners), do: owners
  defp extract_owners(_), do: []

  defp extract_nominee_risk_assessment(%{nominee_risk_assessment: assessment}) when is_map(assessment) do
    assessment
  end

  defp extract_nominee_risk_assessment(_), do: nil

  defp unwrap_ubo_intelligence({:ok, data}) when is_map(data), do: data
  defp unwrap_ubo_intelligence(data) when is_map(data), do: data
  defp unwrap_ubo_intelligence(_), do: nil

  @doc false
  # The sources a vetting of `depth` could not read (GitLab #2105), in `sources_for_depth/1`
  # order: an adapter error (court cases and executors carry `checked: false`; ISIR
  # `error: true`; tax `status: :unknown`; the Commercial Register `{:error, _}`), a sanctions
  # list that failed, or a lookup that never answered (timed out, so its key is absent). Only the
  # lookups `depth` runs are judged (`lookups_for_depth/1`): a source a depth does not consult
  # is out of scope, never unread. Public for offline tests.
  @spec sources_not_checked(map(), atom()) :: [atom()]
  def sources_not_checked(vetting_data, depth) do
    unread_sources(vetting_data, lookups_for_depth(depth))
  end

  @doc false
  # The unread sources among those `lookups` read, in `@source_order`. A lookup that is not in
  # `lookups` is not judged, so its absent key does not make its sources unread. Public for
  # offline tests.
  @spec unread_sources(map(), [atom()]) :: [atom()]
  def unread_sources(vetting_data, lookups) do
    unread = Enum.flat_map(lookups, &lookup_unread(&1, Map.get(vetting_data, &1)))
    Enum.filter(@source_order, &(&1 in unread))
  end

  defp lookup_unread(:insolvency, insolvency), do: isir_unread(insolvency)
  defp lookup_unread(:commercial_register, register), do: commercial_register_unread(register)
  defp lookup_unread(:court_cases, court_cases), do: checked_flag_unread(court_cases, :court_cases)
  defp lookup_unread(:executions, executions), do: checked_flag_unread(executions, :executors)
  defp lookup_unread(:sanctions, sanctions), do: sanctions_unread(sanctions)
  defp lookup_unread(:tax_compliance, tax), do: tax_unread(tax)
  defp lookup_unread(:ubo_intelligence, ubo), do: hlidac_unread(ubo)

  # A legal status with no registration status was not established: `check_legal_status/1`
  # reads it as inactive, which is not a finding either (GitLab #2120).
  defp lookup_unread(:legal_status, %{status: status}) when status in [nil, ""], do: [:legal_status]

  # A lookup that only feeds the score and did not answer (raised, exited or timed out, so
  # its key is absent): the score would read the missing answer as clean (GitLab #2120).
  defp lookup_unread(lookup, nil) when lookup in @score_only_lookups, do: [lookup]
  defp lookup_unread(_lookup, _value), do: []

  # Hlídač státu is read only when `UboIntelligence` consulted it and it answered
  # (`hlidac_statu_intelligence.available`). Not consulted (a legal form other than akciová
  # společnost) is not unread (`sources_not_consulted/2`); consulted without an answer, a
  # failed lookup, or one that never answered (absent key) is (GitLab #2120).
  defp hlidac_unread({:ok, %{} = ubo}), do: hlidac_unread(ubo)

  defp hlidac_unread(%{} = ubo) do
    cond do
      Map.get(ubo, :hlidac_statu_consulted) == false -> []
      get_in(ubo, [:hlidac_statu_intelligence, :available]) == true -> []
      true -> [:hlidac_statu]
    end
  end

  defp hlidac_unread(_error_or_absent), do: [:hlidac_statu]

  @doc false
  # The sources a vetting of `depth` consults only for some companies and did not consult for
  # this one (GitLab #2120): Hlídač státu when `UboIntelligence` answered without consulting it
  # (`hlidac_statu_consulted: false`). Such a source is neither checked nor unread: it is left
  # out of `sources_checked` and does not change compliance. Public for offline tests.
  @spec sources_not_consulted(map(), atom()) :: [atom()]
  def sources_not_consulted(vetting_data, depth) do
    consulted_ubo? = :ubo_intelligence in lookups_for_depth(depth)

    case Map.get(vetting_data, :ubo_intelligence) do
      {:ok, %{hlidac_statu_consulted: false}} when consulted_ubo? -> [:hlidac_statu]
      %{hlidac_statu_consulted: false} when consulted_ubo? -> [:hlidac_statu]
      _consulted_or_unread -> []
    end
  end

  defp isir_unread(%{has_insolvency: _} = insolvency) do
    if Map.get(insolvency, :error), do: [:isir], else: []
  end

  defp isir_unread(_absent), do: [:isir]

  # The lookup value is `CommercialRegister.get_details/2`'s answer as is: `{:ok, details}` with
  # a details map, or `{:error, reason}`. Anything else (absent, `{:ok, nil}`, a bare map, which
  # the lookup cannot return) is not a read register.
  defp commercial_register_unread({:ok, details}) when is_map(details), do: []
  defp commercial_register_unread(_error_or_absent), do: [:commercial_register]

  defp checked_flag_unread(%{checked: true}, _source), do: []
  defp checked_flag_unread(_unread, source), do: [source]

  @sanctions_sources %{
    eu_consolidated: :eu_sanctions,
    ofac_sdn: :ofac_sanctions,
    un_sanctions: :un_sanctions
  }

  # `Sanctions.screen_entity/3` lists every requested list in its own `sources_checked` even
  # when one failed; the failures are in `errors` as `{list, reason}`: a failed download, a
  # body with no entry, or a list that did not answer in time (GitLab #2120).
  defp sanctions_unread(%{has_sanctions_hit: _} = sanctions) do
    all = Map.values(@sanctions_sources)

    if Map.has_key?(sanctions, :error) do
      all
    else
      sanctions
      |> Map.get(:errors, [])
      |> Enum.flat_map(fn
        {list, _reason} -> List.wrap(Map.get(@sanctions_sources, list, all))
        # An error that does not name its list could be any of them.
        _unnamed -> all
      end)
    end
  end

  defp sanctions_unread(_absent), do: Map.values(@sanctions_sources)

  # Read only with the status a read register gives (`tax_compliance_from_result/1`) and no
  # error: `error: nil` alone is not a failure, and an `{:error, nil}` answer is still unread
  # because its status is `:unknown`.
  @tax_read_statuses [:listed, :not_listed]

  defp tax_unread(%{is_unreliable_payer: _} = tax) do
    if Map.get(tax, :error) == nil and Map.get(tax, :status) in @tax_read_statuses,
      do: [],
      else: [:tax_authority_unreliable_payer]
  end

  defp tax_unread(_absent), do: [:tax_authority_unreliable_payer]

  # The sources a vetting of `depth` consults: ARES (read before any lookup) and the sources
  # of the lookups `depth` runs, in `@source_order` (GitLab #2105). `sources_checked` is this
  # list minus `sources_not_checked/2`. Public for offline tests.
  @doc false
  @spec sources_for_depth(atom()) :: [atom()]
  def sources_for_depth(depth) do
    consulted =
      depth
      |> lookups_for_depth()
      |> Enum.flat_map(&Keyword.fetch!(@lookup_sources, &1))

    Enum.filter(@source_order, &(&1 == :ares or &1 in consulted))
  end

  defp generate_vetting_id do
    "VET-#{Date.utc_today() |> Date.to_iso8601(:basic)}-#{:rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")}"
  end

  # Helper: Check if company is inactive but not in liquidation
  defp not_active_and_not_in_liquidation?(vetting_data) do
    not_active = get_in(vetting_data, [:legal_status, :active]) == false
    not_in_liquidation = get_in(vetting_data, [:legal_status, :in_liquidation]) != true
    not_active and not_in_liquidation
  end

  # ARCHER SUPREME: Helper function to detect multiple critical legal issues
  # This represents a pattern of serious legal and financial distress
  defp has_multiple_critical_issues?(vetting_data) do
    # Count serious indicators
    insolvency_indicator = get_in(vetting_data, [:insolvency, :has_insolvency]) == true
    court_cases_indicator = (get_in(vetting_data, [:court_cases, :total]) || 0) >= 3
    executions_indicator = (get_in(vetting_data, [:executions, :total]) || 0) >= 2
    inactive_indicator = get_in(vetting_data, [:legal_status, :active]) == false

    # Multiple critical issues = 2 or more serious indicators present
    serious_count =
      [insolvency_indicator, court_cases_indicator, executions_indicator, inactive_indicator]
      |> Enum.count(&(&1 == true))

    serious_count >= 2
  end

  # ARCHER SUPREME v2.0: Court ruling detection functions
  # These functions detect legal restrictions from "ostatní skutečnosti" section

  # Detects court-imposed business restrictions (10-year subsidy ban, etc.)
  defp has_court_imposed_restrictions?(vetting_data) do
    commercial_register = get_in(vetting_data, [:commercial_register]) || %{}
    other_facts = Map.get(commercial_register, :other_facts) || Map.get(commercial_register, "other_facts") || ""

    # ARCHER SUPREME v4.0: DEFENSIVE FIX - Handle potential malformed data
    # Ensure other_facts is a binary string and safe for regex processing
    safe_other_facts =
      case other_facts do
        s when is_binary(s) -> s
        # Convert list to JSON string
        s when is_list(s) -> Jason.encode!(s)
        # Convert any other type to string representation
        s -> inspect(s)
      end

    # Check for court-imposed restrictions patterns
    # Czech: "soud", "zákaz", "dotace", "veřejné zakázky", "omezení"
    # English: "court", "ban", "subsidy", "public contract", "restriction"
    # ARCHER SUPREME v3.0: CRITICAL FIX - Handle Czech verb forms (zakázal, zakázala, etc.)
    restriction_patterns = [
      # "soud zákaz" (noun - exact diacritics)
      ~r/soud.*zákaz/i,
      # "soud zakaz" (noun - no diacritics)
      ~r/soud.*zakaz/i,
      # "soud zakázal" (verb past tense masculine)
      ~r/soud.*zakázal/i,
      # "soud zakazal" (verb - no diacritics)
      ~r/soud.*zakazal/i,
      # "soud zakázala" (verb past tense feminine)
      ~r/soud.*zakázala/i,
      # "soud zakazala" (verb - no diacritics)
      ~r/soud.*zakazala/i,
      # "krajský soud" with diacritics
      ~r/krajský.*soud/i,
      # "krajsky soud" without diacritics
      ~r/krajsky.*soud/i,
      # "zákaz dotací" with variations
      ~r/zákaz.*dotac/i,
      # "zakaz dotaci" without diacritics
      ~r/zakaz.*dotac/i,
      # "zákaz veřejných" with diacritics
      ~r/zákaz.*veřejn/i,
      # "zakaz verejnych" without diacritics
      ~r/zakaz.*verejn/i,
      # "omezení dotací"
      ~r/omezen.*dotac/i,
      # "rozhodl o zákazu"
      ~r/rozhodl.*zákaz/i,
      # "rozhodl o zakazu" (no diacritics)
      ~r/rozhodl.*zakaz/i,
      ~r/court.*ban/i,
      ~r/court.*restriction/i,
      ~r/subsidy.*ban/i,
      ~r/public.*contract.*ban/i
    ]

    Enum.any?(restriction_patterns, fn pattern ->
      Regex.match?(pattern, safe_other_facts)
    end)
  rescue
    error ->
      Logger.error(
        "ARCHER SUPREME v4.0: Court restrictions detection failed: #{inspect(error)}, vetting_data: #{inspect(vetting_data)}"
      )

      # Return false on error to allow vetting to continue
      false
  end

  # Detects prohibition from receiving public funds
  defp cannot_receive_public_funds?(vetting_data) do
    commercial_register = get_in(vetting_data, [:commercial_register]) || %{}
    other_facts = Map.get(commercial_register, :other_facts) || Map.get(commercial_register, "other_facts") || ""

    # ARCHER SUPREME v4.0: DEFENSIVE FIX - Handle potential malformed data
    safe_other_facts =
      case other_facts do
        s when is_binary(s) -> s
        s when is_list(s) -> Jason.encode!(s)
        s -> inspect(s)
      end

    # Check for public fund restrictions
    # ARCHER SUPREME v3.0: Enhanced patterns for Czech fund restrictions - FIXED diacritics
    fund_restriction_patterns = [
      # "nemůže přijímat dotace" (exact)
      ~r/nemůže.*přijímat.*dotac/i,
      # "nemuze prijimat dotace" (no diacritics)
      ~r/nemuze.*prijimat.*dotac/i,
      # "zákaz čerpání dotací"
      ~r/zákaz.*čerpání.*dotac/i,
      # "zakaz cerpani dotaci" (no diacritics)
      ~r/zakaz.*cerpani.*dotac/i,
      # "vyloučena z veřejných"
      ~r/vyloučen.*veřejn/i,
      # "vyloucena z verejnych" (no diacritics)
      ~r/vyloucen.*verejn/i,
      # "zákaz veřejných zakázek"
      ~r/zákaz.*veřejn.*zakázek/i,
      # "zakaz verejnych zakazek" (no diacritics)
      ~r/zakaz.*verejn.*zakazek/i,
      # "nemůže účastnit veřejných zakázek"
      ~r/nemůže.*účastnit.*veřejn/i,
      # "nemuze ucastnit verejnych zakazek" (no diacritics)
      ~r/nemuze.*ucastnit.*verejn/i,
      ~r/cannot.*receive.*subsid/i,
      ~r/prohibited.*public.*fund/i,
      ~r/excluded.*public.*contract/i,
      ~r/ban.*public.*procurement/i
    ]

    Enum.any?(fund_restriction_patterns, fn pattern ->
      Regex.match?(pattern, safe_other_facts)
    end)
  rescue
    error ->
      Logger.error("ARCHER SUPREME v4.0: Public funds restriction detection failed: #{inspect(error)}")
      false
  end

  # Detects criminal court rulings
  defp has_criminal_court_ruling?(vetting_data) do
    commercial_register = get_in(vetting_data, [:commercial_register]) || %{}
    other_facts = Map.get(commercial_register, :other_facts) || Map.get(commercial_register, "other_facts") || ""

    # ARCHER SUPREME v4.0: DEFENSIVE FIX - Handle potential malformed data
    safe_other_facts =
      case other_facts do
        s when is_binary(s) -> s
        s when is_list(s) -> Jason.encode!(s)
        s -> inspect(s)
      end

    # Check for criminal court proceedings patterns
    # ARCHER SUPREME v3.0: Enhanced criminal court detection - FIXED diacritics
    criminal_patterns = [
      # "trestní řízení" (exact)
      ~r/trestní.*řízení/i,
      # "trestni rizeni" (no diacritics)
      ~r/trestni.*rizeni/i,
      # "krajský soud rozhodl"
      ~r/krajský.*soud.*rozhodl/i,
      # "krajsky soud rozhodl" (no diacritics)
      ~r/krajsky.*soud.*rozhodl/i,
      # "rozsudek soudu"
      ~r/rozsudek.*soudu/i,
      # "odsouzení k" (exact)
      ~r/odsouzení.*k/i,
      # "odsouzeni k" (no diacritics)
      ~r/odsouzeni.*k/i,
      # "trestný čin" (exact)
      ~r/trestný.*čin/i,
      # "trestny cin" (no diacritics)
      ~r/trestny.*cin/i,
      ~r/criminal.*proceed/i,
      ~r/court.*ruling/i,
      ~r/criminal.*court/i,
      ~r/court.*judgment/i
    ]

    Enum.any?(criminal_patterns, fn pattern ->
      Regex.match?(pattern, safe_other_facts)
    end)
  rescue
    error ->
      Logger.error("ARCHER SUPREME v4.0: Criminal court ruling detection failed: #{inspect(error)}")
      false
  end

  # ARCHER SUPREME v6.1: Check for court rulings in Commercial Register data
  defp has_commercial_register_court_ruling?(vetting_data) do
    case get_in(vetting_data, [:commercial_register]) do
      {:ok, %{other_facts: other_facts}} when is_binary(other_facts) ->
        # Check for Czech court ruling patterns
        court_patterns = [
          # "rozsudku krajského soudu"
          ~r/rozsudku.*krajského.*soudu/i,
          # "soud rozhodl"
          ~r/soud.*rozhodl/i,
          # "na základě rozsudku"
          ~r/na základě.*rozsudku/i,
          # "zákaz dotací" (subsidy ban)
          ~r/zákaz.*dotac/i,
          # "zákaz přijímat" (ban on receiving)
          ~r/zákaz.*přijímat/i,
          # "nemůže přijímat dotace"
          ~r/nemůže.*přijímat.*dotac/i,
          # "10 let zákaz" (X years ban)
          ~r/\d+.*let.*zákaz/i
        ]

        Enum.any?(court_patterns, fn pattern ->
          Regex.match?(pattern, other_facts)
        end)

      _ ->
        false
    end
  end

  # ARCHER SUPREME v6.1: Fetch Commercial Register data for court ruling analysis
  defp fetch_commercial_register_data(ico) do
    case CommercialRegister.get_details(ico) do
      {:ok, data} ->
        {:ok, data}

      {:error, reason} ->
        Logger.warning("Failed to fetch Commercial Register data for ICO #{ico}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Check for criminal conviction from Hlídač státu UBO intelligence
  defp has_criminal_conviction?(vetting_data) do
    case get_in(vetting_data, [:ubo_intelligence]) do
      {:ok, ubo_intel} when is_map(ubo_intel) ->
        # Check criminal records from Hlídač státu
        criminal_records =
          get_in(ubo_intel, [:criminal_records]) ||
            get_in(ubo_intel, [:hlidac_statu_intelligence, :criminal_records])

        case criminal_records do
          %{has_records: true} -> true
          _ -> false
        end

      ubo_intel when is_map(ubo_intel) ->
        # Already unwrapped
        criminal_records =
          get_in(ubo_intel, [:criminal_records]) ||
            get_in(ubo_intel, [:hlidac_statu_intelligence, :criminal_records])

        case criminal_records do
          %{has_records: true} -> true
          _ -> false
        end

      _ ->
        false
    end
  end
end
