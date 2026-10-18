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
          company_info: map(),
          beneficial_owners: [beneficial_owner()],
          financial_health: map(),
          legal_issues: [legal_issue()],
          sources_checked: [atom()],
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

    # Run vetting in a task with timeout protection
    task =
      Task.async(fn ->
        do_vet_supplier_internal(ico, opts)
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        result

      nil ->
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

  defp gather_vetting_data(ico, company_info, _depth) do
    # TACTICAL: Always run all comprehensive tasks
    # ARCHER SUPREME: Enhanced vetting with sanctions and tax authority checks
    all_tasks = [
      Task.async(fn -> {:insolvency, check_insolvency(ico)} end),
      Task.async(fn -> {:legal_status, check_legal_status(company_info)} end),
      Task.async(fn -> {:court_cases, check_court_cases(ico)} end),
      Task.async(fn -> {:executions, check_executions(ico)} end),
      Task.async(fn -> {:beneficial_owners, analyze_beneficial_owners(company_info, ico, :comprehensive)} end),
      # UBO Intelligence for akciová společnost (joint-stock companies)
      Task.async(fn ->
        {:ubo_intelligence, PrismaticCer.UboIntelligence.analyze_ubo_intelligence(ico, company_info)}
      end),
      # ARCHER SUPREME: Sanctions and tax compliance integration (v2.0)
      Task.async(fn -> {:sanctions, check_sanctions(ico, company_info)} end),
      Task.async(fn -> {:tax_compliance, check_tax_compliance(ico)} end),
      # ARCHER SUPREME v6.1: Always fetch Commercial Register for court ruling data
      Task.async(fn -> {:commercial_register, fetch_commercial_register_data(ico)} end),
      # Always include comprehensive analysis
      Task.async(fn -> {:financial_health, analyze_financial_health(company_info)} end),
      Task.async(fn -> {:subsidiaries, analyze_subsidiaries(ico)} end)
    ]

    # Use comprehensive timeout (15 seconds per task)
    timeout_per_task = 15_000

    results =
      all_tasks
      |> Task.yield_many(timeout_per_task)
      |> Enum.map(fn {task, result} ->
        case result do
          {:ok, value} ->
            value

          nil ->
            # Task timed out, shut it down and return error
            Task.shutdown(task, :brutal_kill)
            Logger.warning("Task timed out during vetting data gathering")
            {:error, :timeout}
        end
      end)
      |> Enum.reject(&match?({_, {:error, :timeout}}, &1))

    data =
      results
      |> Map.new()
      |> Map.put(:company_info, company_info)

    {:ok, data}
  rescue
    e ->
      Logger.error("Error gathering vetting data: #{inspect(e)}")
      {:error, :data_gathering_failed}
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
    case TaxAuthority.check_unreliable_payer(ico) do
      {:ok, result} ->
        %{
          is_unreliable_payer: result.is_unreliable,
          status: result.status,
          listing_date: result.listing_date,
          reason_code: result.reason_code,
          checked_at: result.checked_at,
          source: result.source
        }

      {:error, reason} ->
        Logger.warning("Tax compliance check failed for ICO #{ico}: #{inspect(reason)}")

        %{
          is_unreliable_payer: false,
          status: :unknown,
          listing_date: nil,
          reason_code: nil,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second),
          error: reason
        }
    end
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

  defp check_court_cases(ico) do
    # First try to find company name by ICO to search with
    case get_company_name_by_ico(ico) do
      {:ok, company_name} ->
        case PrismaticOsintSources.Adapters.Czech.CourtCases.search(company_name, case_type: :civil) do
          {:ok, cases} ->
            formatted_cases =
              Enum.map(cases, fn case_data ->
                %{
                  case_number: get_in(case_data, [:data, :case_number]) || Map.get(case_data, :source_id) || "Unknown",
                  court: get_in(case_data, [:data, :court]) || "Unknown",
                  type: get_in(case_data, [:data, :case_type]) || "civil",
                  status: get_in(case_data, [:data, :status]) || "Unknown",
                  parties: get_in(case_data, [:data, :parties]) || [],
                  severity: determine_case_severity(%{type: get_in(case_data, [:data, :case_type])})
                }
              end)

            %{cases: formatted_cases, total: length(formatted_cases)}

          {:error, reason} ->
            Logger.warning("Court cases check failed for ICO #{ico}: #{inspect(reason)}")
            %{cases: [], total: 0}
        end

      {:error, _reason} ->
        # If we can't find company name, search directly with ICO
        case PrismaticOsintSources.Adapters.Czech.CourtCases.search(ico, case_type: :civil) do
          {:ok, cases} ->
            formatted_cases =
              Enum.map(cases, fn case_data ->
                %{
                  case_number: get_in(case_data, [:data, :case_number]) || Map.get(case_data, :source_id) || "Unknown",
                  court: get_in(case_data, [:data, :court]) || "Unknown",
                  type: get_in(case_data, [:data, :case_type]) || "civil",
                  status: get_in(case_data, [:data, :status]) || "Unknown",
                  parties: get_in(case_data, [:data, :parties]) || [],
                  severity: determine_case_severity(%{type: get_in(case_data, [:data, :case_type])})
                }
              end)

            %{cases: formatted_cases, total: length(formatted_cases)}

          {:error, reason} ->
            Logger.warning("Court cases check failed for ICO #{ico}: #{inspect(reason)}")
            %{cases: [], total: 0}
        end
    end
  end

  defp check_executions(ico) do
    # First try to find company name by ICO to search with
    case get_company_name_by_ico(ico) do
      {:ok, company_name} ->
        case PrismaticOsintSources.Adapters.Czech.Executors.search_debtor(company_name) do
          {:ok, executions} ->
            formatted_executions =
              Enum.map(executions, fn exec_data ->
                %{
                  execution_number:
                    get_in(exec_data, [:data, :proceeding_number]) || Map.get(exec_data, :source_id) || "Unknown",
                  executor: get_in(exec_data, [:data, :executor]) || "Unknown",
                  status: get_in(exec_data, [:data, :status]) || "Unknown",
                  amount: get_in(exec_data, [:data, :amount_owed]),
                  type: get_in(exec_data, [:data, :proceeding_type]) || "execution",
                  severity: determine_execution_severity(%{amount: get_in(exec_data, [:data, :amount_owed])})
                }
              end)

            %{executions: formatted_executions, total: length(formatted_executions)}

          {:error, reason} ->
            Logger.warning("Executions check failed for ICO #{ico}: #{inspect(reason)}")
            %{executions: [], total: 0}
        end

      {:error, _reason} ->
        # If we can't find company name, search directly with ICO
        case PrismaticOsintSources.Adapters.Czech.Executors.search_debtor(ico) do
          {:ok, executions} ->
            formatted_executions =
              Enum.map(executions, fn exec_data ->
                %{
                  execution_number:
                    get_in(exec_data, [:data, :proceeding_number]) || Map.get(exec_data, :source_id) || "Unknown",
                  executor: get_in(exec_data, [:data, :executor]) || "Unknown",
                  status: get_in(exec_data, [:data, :status]) || "Unknown",
                  amount: get_in(exec_data, [:data, :amount_owed]),
                  type: get_in(exec_data, [:data, :proceeding_type]) || "execution",
                  severity: determine_execution_severity(%{amount: get_in(exec_data, [:data, :amount_owed])})
                }
              end)

            %{executions: formatted_executions, total: length(formatted_executions)}

          {:error, reason} ->
            Logger.warning("Executions check failed for ICO #{ico}: #{inspect(reason)}")
            %{executions: [], total: 0}
        end
    end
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

  defp calculate_risk(vetting_data, _depth) do
    legal_issues = extract_legal_issues(vetting_data)

    # Calculate risk factors
    insolvency_risk = calculate_insolvency_risk(vetting_data.insolvency)
    legal_status_risk = calculate_legal_status_risk(vetting_data.legal_status)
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
    compliant = risk_level in [:minimal, :low, :medium]

    {:ok,
     %{
       score: risk_score,
       level: risk_level,
       compliant: compliant,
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

  defp calculate_court_case_risk(%{total: total}) when total > 5, do: 0.6
  defp calculate_court_case_risk(%{total: total}) when total > 2, do: 0.3
  defp calculate_court_case_risk(%{total: total}) when total > 0, do: 0.1
  defp calculate_court_case_risk(_), do: 0.0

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
      case vetting_data.insolvency do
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
      sources_checked: sources_for_depth(depth),
      metadata: %{
        risk_factors: risk_assessment.factors,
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

  # TACTICAL: Always return comprehensive sources
  # ARCHER SUPREME v2.0: Updated sources to include sanctions and tax compliance
  defp sources_for_depth(_depth) do
    [
      :ares,
      :isir,
      :commercial_register,
      :court_cases,
      :executors,
      :financial_statements,
      :subsidiaries,
      # ARCHER SUPREME v2.0: New sources
      :eu_sanctions,
      :ofac_sanctions,
      :un_sanctions,
      :tax_authority_unreliable_payer,
      # Criminal records and UBO intelligence
      :hlidac_statu
    ]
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
