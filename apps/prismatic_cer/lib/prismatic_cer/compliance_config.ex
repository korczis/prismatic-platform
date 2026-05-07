defmodule PrismaticCer.ComplianceConfig do
  @moduledoc """
  Configuration module for CER compliance vetting modes.

  Allows dynamic switching between minimal (legally required) and
  comprehensive (full OSINT) vetting modes based on business requirements.

  ## Vetting Modes

  ### `:minimal` (DEFAULT)
  - Only legally mandated checks per Law 266/2025 Sb.
  - 2-5 second processing time
  - 10-20 API calls
  - Binary compliance decision
  - Cost: ~€0.05 per check

  ### `:comprehensive`
  - Full OSINT intelligence gathering
  - 30 second processing time
  - 500+ API calls
  - 100-level risk scoring
  - Cost: ~€2.50 per check

  ### `:adaptive`
  - Starts with minimal
  - Escalates to comprehensive based on triggers
  - Optimizes cost vs. risk

  ## Configuration

      # In config/config.exs
      config :prismatic_cer,
        vetting_mode: :minimal,
        escalation_triggers: [:criminal_found, :high_risk_position],
        position_requirements: %{
          "CEO" => :comprehensive,
          "CFO" => :comprehensive,
          "IT Administrator" => :comprehensive,
          "Intern" => :minimal
        }

  ## Usage

      # Check current mode
      ComplianceConfig.vetting_mode()
      # => :minimal

      # Override for specific check
      ComplianceConfig.vet_employee(name, date, mode: :comprehensive)

      # Check if position requires enhanced vetting
      ComplianceConfig.requires_comprehensive?("CEO")
      # => true
  """

  require Logger

  alias PrismaticCer.{MinimalVetting, Screening, Vetting}

  @default_mode :minimal
  @valid_modes [:minimal, :comprehensive, :adaptive]

  @high_risk_positions [
    "CEO", "CFO", "CTO", "CISO",
    "Director", "Board Member",
    "IT Administrator", "Security Officer",
    "Database Administrator", "Network Administrator",
    "Compliance Officer", "Risk Manager"
  ]

  @minimal_cost 0.05  # EUR per check
  @comprehensive_cost 2.50  # EUR per check

  # ============================================================================
  # Configuration Access
  # ============================================================================

  @doc """
  Returns the current vetting mode from configuration.
  """
  @spec vetting_mode() :: :minimal | :comprehensive | :adaptive
  def vetting_mode do
    Application.get_env(:prismatic_cer, :vetting_mode, @default_mode)
  end

  @doc """
  Sets the vetting mode (runtime configuration).
  """
  @spec set_vetting_mode(:minimal | :comprehensive | :adaptive) :: :ok
  def set_vetting_mode(mode) when mode in @valid_modes do
    Application.put_env(:prismatic_cer, :vetting_mode, mode)
    Logger.info("Vetting mode changed to: #{mode}")
    :ok
  end

  @doc """
  Checks if a position requires comprehensive vetting.
  """
  @spec requires_comprehensive?(String.t()) :: boolean()
  def requires_comprehensive?(position) when is_binary(position) do
    position_requirements = Application.get_env(
      :prismatic_cer,
      :position_requirements,
      %{}
    )

    case Map.get(position_requirements, position) do
      :comprehensive -> true
      :minimal -> false
      nil ->
        # Check if it's a high-risk position by default
        Enum.any?(@high_risk_positions, fn high_risk ->
          String.contains?(
            String.downcase(position),
            String.downcase(high_risk)
          )
        end)
    end
  end

  def requires_comprehensive?(_), do: false

  # ============================================================================
  # Unified Vetting Interface
  # ============================================================================

  @doc """
  Performs employee vetting using configured mode or override.

  ## Options
  - `:mode` - Override vetting mode (:minimal | :comprehensive)
  - `:position` - Employee position (triggers mode selection)
  - `:force_comprehensive` - Force comprehensive mode
  """
  @spec vet_employee(String.t(), Date.t() | nil, keyword()) ::
    {:ok, map()} | {:error, term()}
  def vet_employee(name, birth_date \\ nil, opts \\ []) do
    mode = determine_employee_vetting_mode(name, birth_date, opts)

    Logger.info("Vetting employee '#{name}' using mode: #{mode}")

    case mode do
      :minimal ->
        vet_employee_minimal(name, birth_date, opts)

      :comprehensive ->
        vet_employee_comprehensive(name, birth_date, opts)

      :adaptive ->
        vet_employee_adaptive(name, birth_date, opts)
    end
  end

  @doc """
  Performs supplier vetting using configured mode or override.

  ## Options
  - `:mode` - Override vetting mode
  - `:criticality` - Supplier criticality (:critical | :standard)
  - `:force_comprehensive` - Force comprehensive mode
  """
  @spec vet_supplier(String.t(), keyword()) ::
    {:ok, map()} | {:error, term()}
  def vet_supplier(ico, opts \\ []) do
    mode = determine_supplier_vetting_mode(ico, opts)

    Logger.info("Vetting supplier '#{ico}' using mode: #{mode}")

    case mode do
      :minimal ->
        vet_supplier_minimal(ico, opts)

      :comprehensive ->
        vet_supplier_comprehensive(ico, opts)

      :adaptive ->
        vet_supplier_adaptive(ico, opts)
    end
  end

  # ============================================================================
  # Private - Mode Determination
  # ============================================================================

  defp determine_employee_vetting_mode(_name, _birth_date, opts) do
    cond do
      # Explicit mode override
      Map.get(opts, :mode) in @valid_modes ->
        Map.get(opts, :mode)

      # Force comprehensive flag
      Map.get(opts, :force_comprehensive) ->
        :comprehensive

      # Position-based requirement
      requires_comprehensive?(Map.get(opts, :position)) ->
        :comprehensive

      # Default to configured mode
      true ->
        vetting_mode()
    end
  end

  defp determine_supplier_vetting_mode(_ico, opts) do
    cond do
      # Explicit mode override
      Map.get(opts, :mode) in @valid_modes ->
        Map.get(opts, :mode)

      # Force comprehensive flag
      Map.get(opts, :force_comprehensive) ->
        :comprehensive

      # Critical supplier always gets comprehensive
      Map.get(opts, :criticality) == :critical ->
        :comprehensive

      # Default to configured mode
      true ->
        vetting_mode()
    end
  end

  # ============================================================================
  # Private - Minimal Vetting
  # ============================================================================

  defp vet_employee_minimal(name, birth_date, opts) do
    start_time = System.monotonic_time(:millisecond)

    result = MinimalVetting.check_employee(name, birth_date, opts)

    duration = System.monotonic_time(:millisecond) - start_time
    log_vetting_metrics(:minimal, :employee, duration, @minimal_cost)

    normalize_minimal_employee_result(result)
  end

  defp vet_supplier_minimal(ico, opts) do
    start_time = System.monotonic_time(:millisecond)

    result = MinimalVetting.check_supplier(ico, opts)

    duration = System.monotonic_time(:millisecond) - start_time
    log_vetting_metrics(:minimal, :supplier, duration, @minimal_cost)

    normalize_minimal_supplier_result(result)
  end

  # ============================================================================
  # Private - Comprehensive Vetting
  # ============================================================================

  defp vet_employee_comprehensive(name, birth_date, opts) do
    start_time = System.monotonic_time(:millisecond)

    # Build screening params
    params = %{
      name: name,
      birth_date: birth_date,
      ico: Map.get(opts, :ico),
      position: Map.get(opts, :position),
      email: Map.get(opts, :email)
    }

    result = Screening.screen_employee(params)

    duration = System.monotonic_time(:millisecond) - start_time
    log_vetting_metrics(:comprehensive, :employee, duration, @comprehensive_cost)

    normalize_comprehensive_employee_result(result)
  end

  defp vet_supplier_comprehensive(ico, opts) do
    start_time = System.monotonic_time(:millisecond)

    # Always use comprehensive depth for supplier vetting
    result = Vetting.vet_supplier(ico, Keyword.put(opts, :depth, :comprehensive))

    duration = System.monotonic_time(:millisecond) - start_time
    log_vetting_metrics(:comprehensive, :supplier, duration, @comprehensive_cost)

    result
  end

  # ============================================================================
  # Private - Adaptive Vetting
  # ============================================================================

  defp vet_employee_adaptive(name, birth_date, opts) do
    # Start with minimal check
    {:ok, minimal_result} = vet_employee_minimal(name, birth_date, opts)

    # Check escalation triggers
    if should_escalate_employee?(minimal_result, opts) do
      Logger.info("Escalating to comprehensive vetting for '#{name}'")
      vet_employee_comprehensive(name, birth_date, opts)
    else
      {:ok, minimal_result}
    end
  end

  defp vet_supplier_adaptive(ico, opts) do
    # Start with minimal check
    {:ok, minimal_result} = vet_supplier_minimal(ico, opts)

    # Check escalation triggers
    if should_escalate_supplier?(minimal_result, opts) do
      Logger.info("Escalating to comprehensive vetting for '#{ico}'")
      vet_supplier_comprehensive(ico, opts)
    else
      {:ok, minimal_result}
    end
  end

  defp should_escalate_employee?(result, opts) do
    triggers = Application.get_env(
      :prismatic_cer,
      :escalation_triggers,
      [:criminal_found, :review_required]
    )

    Enum.any?(triggers, fn trigger ->
      case trigger do
        :criminal_found ->
          result[:checks][:criminal] == :found

        :insolvency_active ->
          result[:checks][:insolvency] == :active

        :review_required ->
          Map.get(result, :status) == :review_required

        :high_risk_position ->
          requires_comprehensive?(Map.get(opts, :position))

        _ ->
          false
      end
    end)
  end

  defp should_escalate_supplier?(result, opts) do
    triggers = Application.get_env(
      :prismatic_cer,
      :escalation_triggers,
      [:liquidation, :major_legal_issues, :review_required]
    )

    Enum.any?(triggers, fn trigger ->
      case trigger do
        :liquidation ->
          result[:checks][:registration] == :liquidation

        :inactive ->
          result[:checks][:registration] == :inactive

        :major_legal_issues ->
          result[:checks][:legal_issues] == :major

        :review_required ->
          Map.get(result, :status) == :review_required

        :critical_supplier ->
          Map.get(opts, :criticality) == :critical

        _ ->
          false
      end
    end)
  end

  # ============================================================================
  # Private - Result Normalization
  # ============================================================================

  defp normalize_minimal_employee_result({:ok, result}) do
    {:ok, Map.put(result, :vetting_mode, :minimal)}
  end

  defp normalize_minimal_employee_result(error), do: error

  defp normalize_minimal_supplier_result({:ok, result}) do
    {:ok, Map.put(result, :vetting_mode, :minimal)}
  end

  defp normalize_minimal_supplier_result(error), do: error

  defp normalize_comprehensive_employee_result({:ok, result}) do
    {:ok, Map.put(result, :vetting_mode, :comprehensive)}
  end

  defp normalize_comprehensive_employee_result(error), do: error

  # ============================================================================
  # Private - Metrics & Logging
  # ============================================================================

  defp log_vetting_metrics(mode, entity_type, duration_ms, cost_eur) do
    Logger.info("""
    Vetting completed:
      Mode: #{mode}
      Entity: #{entity_type}
      Duration: #{duration_ms}ms
      Cost: €#{cost_eur}
    """)

    # Emit telemetry event for monitoring
    :telemetry.execute(
      [:prismatic_cer, :vetting, :complete],
      %{
        duration_ms: duration_ms,
        cost_eur: cost_eur
      },
      %{
        mode: mode,
        entity_type: entity_type
      }
    )
  end

  # ============================================================================
  # Cost Analysis
  # ============================================================================

  @doc """
  Calculates vetting costs for a given volume and mode mix.

  ## Example

      ComplianceConfig.calculate_costs(1000, minimal: 0.8, comprehensive: 0.2)
      # => %{
      #   minimal_cost: 40.0,
      #   comprehensive_cost: 500.0,
      #   total_cost: 540.0,
      #   average_cost: 0.54
      # }
  """
  @spec calculate_costs(integer(), keyword()) :: map()
  def calculate_costs(volume, mode_distribution \\ [minimal: 1.0]) do
    minimal_ratio = Keyword.get(mode_distribution, :minimal, 0.0)
    comprehensive_ratio = Keyword.get(mode_distribution, :comprehensive, 0.0)

    minimal_count = round(volume * minimal_ratio)
    comprehensive_count = round(volume * comprehensive_ratio)

    minimal_total = minimal_count * @minimal_cost
    comprehensive_total = comprehensive_count * @comprehensive_cost
    total = minimal_total + comprehensive_total

    %{
      volume: volume,
      minimal_count: minimal_count,
      comprehensive_count: comprehensive_count,
      minimal_cost: minimal_total,
      comprehensive_cost: comprehensive_total,
      total_cost: total,
      average_cost: if(volume > 0, do: total / volume, else: 0)
    }
  end

  @doc """
  Estimates annual costs based on expected volumes.
  """
  @spec estimate_annual_costs(integer(), integer(), keyword()) :: map()
  def estimate_annual_costs(employees_per_month, suppliers_per_month, opts \\ []) do
    employee_mode_mix = Keyword.get(opts, :employee_mix, [minimal: 0.9, comprehensive: 0.1])
    supplier_mode_mix = Keyword.get(opts, :supplier_mix, [minimal: 0.7, comprehensive: 0.3])

    annual_employees = employees_per_month * 12
    annual_suppliers = suppliers_per_month * 12

    employee_costs = calculate_costs(annual_employees, employee_mode_mix)
    supplier_costs = calculate_costs(annual_suppliers, supplier_mode_mix)

    %{
      annual_employees: annual_employees,
      annual_suppliers: annual_suppliers,
      employee_costs: employee_costs,
      supplier_costs: supplier_costs,
      total_annual_cost: employee_costs.total_cost + supplier_costs.total_cost,
      monthly_average: (employee_costs.total_cost + supplier_costs.total_cost) / 12
    }
  end
end
