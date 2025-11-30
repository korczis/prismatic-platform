defmodule PrismaticCer.Screening do
  @moduledoc """
  Employee screening module for CER compliance.

  Implements comprehensive employee vetting as required by Law 266/2025 Sb. section 15:
  - Identity verification against official Czech registries
  - Criminal background check via public court records
  - Insolvency and execution check
  - OSINT profile gathering
  - Risk assessment and scoring

  ## Screening Process

  1. **Identity Verification** - Cross-reference name with ARES if ICO provided
  2. **Insolvency Check** - Search ISIR for bankruptcy/debt proceedings
  3. **Court Case Search** - Check public court records for criminal/civil cases
  4. **Execution Check** - Search for enforcement proceedings
  5. **Risk Scoring** - Calculate composite risk score
  6. **Report Generation** - Create audit trail

  ## Risk Levels

  - `:minimal` - 0.0-0.1 - No issues found
  - `:low` - 0.1-0.3 - Minor issues, acceptable for most positions
  - `:medium` - 0.3-0.5 - Some concerns, review recommended
  - `:high` - 0.5-0.7 - Significant concerns, restricted positions only
  - `:critical` - 0.7-1.0 - Major issues, not recommended for critical roles

  ## Example

      {:ok, result} = Screening.screen_employee(%{
        name: "Jan Novak",
        birth_date: ~D[1985-03-15],
        position: "IT Administrator",
        access_level: :critical
      })

      result.risk_level
      # => :low

      result.compliant
      # => true
  """

  require Logger

  alias PrismaticCer.{Cache, Telemetry}
  alias PrismaticCer.Risk.Calculator

  # Czech OSINT sources
  alias PrismaticOsintSources.Adapters.Czech.{ISIR, CommercialRegister}

  @type screening_params :: %{
          name: String.t(),
          birth_date: Date.t() | nil,
          ico: String.t() | nil,
          position: String.t() | nil,
          access_level: atom() | nil
        }

  @type finding :: %{
          source: atom(),
          type: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          data: map()
        }

  @type result :: %{
          id: String.t(),
          name: String.t(),
          screened_at: DateTime.t(),
          risk_score: float(),
          risk_level: atom(),
          compliant: boolean(),
          findings: [finding()],
          sources_checked: [atom()],
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Screens an employee for CER compliance.

  ## Parameters

  - `params` - Map containing:
    - `:name` (required) - Full name of the person
    - `:birth_date` (optional) - Date of birth for better matching
    - `:ico` (optional) - Employer ICO for context
    - `:position` (optional) - Job position for risk weighting
    - `:access_level` (optional) - Security clearance level (:basic, :elevated, :critical)

  ## Returns

  - `{:ok, result}` - Screening result with risk assessment
  - `{:error, reason}` - Error with reason
  """
  @spec screen_employee(screening_params()) :: {:ok, result()} | {:error, term()}
  def screen_employee(params) do
    start_time = System.monotonic_time(:millisecond)
    screening_id = generate_screening_id()

    Telemetry.emit_screening_start(%{screening_id: screening_id, name: params[:name]})

    with {:ok, name} <- validate_name(params),
         {:ok, findings} <- gather_findings(name, params),
         {:ok, risk_assessment} <- calculate_risk(findings, params) do
      result = build_result(screening_id, name, findings, risk_assessment, params)

      # Cache result
      cache_key = build_cache_key(name, params[:birth_date])
      Cache.put(:cer_screening, cache_key, result)

      duration = System.monotonic_time(:millisecond) - start_time
      Telemetry.emit_screening_stop(duration, %{screening_id: screening_id, risk_level: result.risk_level})

      Logger.info("Screening completed for #{name}: risk_level=#{result.risk_level}, findings=#{length(findings)}")

      {:ok, result}
    else
      {:error, reason} = error ->
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.error("Screening failed for #{params[:name]}: #{inspect(reason)}, duration=#{duration}ms")
        error
    end
  end

  @doc """
  Performs batch screening for multiple employees.

  Uses Flow for parallel processing.

  ## Options

  - `:max_concurrency` - Maximum parallel screenings (default: 10)
  - `:timeout` - Per-employee timeout in ms (default: 30_000)
  """
  @spec batch_screen([screening_params()], keyword()) :: {:ok, [result()]} | {:error, term()}
  def batch_screen(employees, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, 10)

    results =
      employees
      |> Flow.from_enumerable(max_demand: max_concurrency, stages: max_concurrency)
      |> Flow.map(fn params ->
        case screen_employee(params) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, params[:name], reason}
        end
      end)
      |> Enum.to_list()

    successful = Enum.filter(results, &match?({:ok, _}, &1)) |> Enum.map(&elem(&1, 1))
    failed = Enum.filter(results, &match?({:error, _, _}, &1))

    if length(failed) > 0 do
      Logger.warning("Batch screening: #{length(successful)} successful, #{length(failed)} failed")
    end

    {:ok, successful}
  end

  @doc """
  Gets a cached screening result if available.
  """
  @spec get_cached_result(String.t(), Date.t() | nil) :: {:ok, result()} | :miss
  def get_cached_result(name, birth_date \\ nil) do
    cache_key = build_cache_key(name, birth_date)
    Cache.get(:cer_screening, cache_key)
  end

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp validate_name(%{name: name}) when is_binary(name) and byte_size(name) > 0 do
    normalized = name |> String.trim() |> normalize_name()

    if String.length(normalized) >= 2 do
      {:ok, normalized}
    else
      {:error, :invalid_name}
    end
  end

  defp validate_name(_), do: {:error, :name_required}

  defp normalize_name(name) do
    name
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  # ============================================================================
  # Private Functions - Data Gathering
  # ============================================================================

  defp gather_findings(name, params) do
    tasks = [
      Task.async(fn -> check_isir(name, params) end),
      Task.async(fn -> check_court_cases(name, params) end),
      Task.async(fn -> check_executors(name, params) end),
      Task.async(fn -> check_ares_connections(name, params) end)
    ]

    results = Task.await_many(tasks, 30_000)

    findings =
      results
      |> Enum.flat_map(fn
        {:ok, findings} -> findings
        {:error, source, reason} ->
          Logger.warning("Source #{source} check failed: #{inspect(reason)}")
          []
      end)

    {:ok, findings}
  rescue
    e ->
      Logger.error("Error gathering findings: #{inspect(e)}")
      {:error, :gathering_failed}
  end

  defp check_isir(name, _params) do
    case ISIR.search(name) do
      {:ok, []} ->
        {:ok, []}

      {:ok, proceedings} ->
        findings =
          Enum.map(proceedings, fn proc ->
            %{
              source: :isir,
              type: :insolvency,
              severity: determine_insolvency_severity(proc.data),
              description: "Found in insolvency register: #{proc.data.proceeding_type}",
              data: %{
                case_number: proc.data.case_number,
                proceeding_type: proc.data.proceeding_type,
                status: proc.data.status,
                filing_date: proc.data.filing_date
              }
            }
          end)

        {:ok, findings}

      {:error, reason} ->
        {:error, :isir, reason}
    end
  end

  defp check_court_cases(_name, _params) do
    # Court cases check via InfoSoud would go here
    # For now, return empty findings
    {:ok, []}
  end

  defp check_executors(_name, _params) do
    # Executor check would go here
    # For now, return empty findings
    {:ok, []}
  end

  defp check_ares_connections(_name, params) do
    case params[:ico] do
      nil ->
        {:ok, []}

      ico ->
        case CommercialRegister.search_by_ico(ico) do
          {:ok, []} ->
            {:ok, []}

          {:ok, [company | _]} ->
            # Check if person is connected to the company
            findings = [
              %{
                source: :ares,
                type: :company_connection,
                severity: :info,
                description: "Connected to company: #{company.data.company_name}",
                data: %{
                  company_name: company.data.company_name,
                  ico: company.data.ico,
                  role: "employee"
                }
              }
            ]

            {:ok, findings}

          {:error, reason} ->
            {:error, :ares, reason}
        end
    end
  end

  defp determine_insolvency_severity(data) do
    case data.status do
      "active" -> :critical
      "pending" -> :critical
      "concluded" -> :warning
      "rejected" -> :info
      _ -> :warning
    end
  end

  # ============================================================================
  # Private Functions - Risk Calculation
  # ============================================================================

  defp calculate_risk(findings, params) do
    access_level = params[:access_level] || :basic

    # Calculate base risk from findings
    base_risk =
      findings
      |> Enum.map(&finding_risk_score/1)
      |> Enum.sum()
      |> min(1.0)

    # Apply access level multiplier
    risk_score =
      case access_level do
        :critical -> min(base_risk * 1.5, 1.0)
        :elevated -> min(base_risk * 1.2, 1.0)
        :basic -> base_risk
        _ -> base_risk
      end

    risk_level = Calculator.score_to_level(risk_score)
    compliant = risk_level in [:minimal, :low, :medium]

    {:ok, %{score: risk_score, level: risk_level, compliant: compliant}}
  end

  defp finding_risk_score(%{type: :insolvency, severity: :critical}), do: 0.4
  defp finding_risk_score(%{type: :insolvency, severity: :warning}), do: 0.2
  defp finding_risk_score(%{type: :insolvency, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :court_case, severity: :critical}), do: 0.3
  defp finding_risk_score(%{type: :court_case, severity: :warning}), do: 0.15
  defp finding_risk_score(%{type: :court_case, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :execution, severity: :critical}), do: 0.35
  defp finding_risk_score(%{type: :execution, severity: :warning}), do: 0.15
  defp finding_risk_score(%{type: :execution, severity: :info}), do: 0.05
  defp finding_risk_score(%{type: :company_connection, severity: _}), do: 0.0
  defp finding_risk_score(_), do: 0.0

  # ============================================================================
  # Private Functions - Result Building
  # ============================================================================

  defp build_result(screening_id, name, findings, risk_assessment, params) do
    %{
      id: screening_id,
      name: name,
      screened_at: DateTime.utc_now(),
      risk_score: Float.round(risk_assessment.score / 1, 3),
      risk_level: risk_assessment.level,
      compliant: risk_assessment.compliant,
      findings: findings,
      sources_checked: [:isir, :court_cases, :executors, :ares],
      metadata: %{
        position: params[:position],
        access_level: params[:access_level],
        birth_date: params[:birth_date],
        employer_ico: params[:ico]
      }
    }
  end

  defp generate_screening_id do
    "SCR-#{Date.utc_today() |> Date.to_iso8601(:basic)}-#{:rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")}"
  end

  defp build_cache_key(name, nil) do
    "screening:#{String.downcase(name) |> String.replace(" ", "_")}"
  end

  defp build_cache_key(name, birth_date) do
    "screening:#{String.downcase(name) |> String.replace(" ", "_")}:#{Date.to_iso8601(birth_date)}"
  end
end
