defmodule PrismaticManipulation.Safety.TrinityIntegration do
  @moduledoc """
  Trinity Gate integration for manipulation safety verification.

  Implements the 4-layer Trinity Gate validation:
  1. Structural Consistency - Graph-based validation
  2. Logical Consistency - Rule-based checks
  3. Formal Necessity - Modal logic verification
  4. Consciousness Check - Meta-level validation

  ## Usage

      case TrinityIntegration.verify(operation, variant, context) do
        {:ok, verification} ->
          # All gates passed
        {:error, {:gate_failed, gate, reason}} ->
          # Specific gate failed
      end

  """

  require Logger

  @gates [:structural, :logical, :formal, :consciousness]

  @type gate :: :structural | :logical | :formal | :consciousness

  @type verification_result :: %{
          passed: boolean(),
          gates_passed: [gate()],
          gates_failed: [{gate(), term()}],
          confidence: float(),
          timestamp: DateTime.t()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Verify operation through all Trinity Gates.

  Returns verification result indicating which gates passed/failed.
  """
  @spec verify(operation :: atom(), variant :: atom(), context :: map()) ::
          {:ok, verification_result()} | {:error, term()}
  def verify(operation, variant, context) do
    results =
      @gates
      |> Enum.map(fn gate ->
        case apply_gate(gate, operation, variant, context) do
          :ok -> {gate, :passed}
          {:error, reason} -> {gate, {:failed, reason}}
        end
      end)

    passed = Enum.filter(results, fn {_, status} -> status == :passed end) |> Enum.map(&elem(&1, 0))
    failed = Enum.filter(results, fn {_, status} -> status != :passed end)
             |> Enum.map(fn {gate, {:failed, reason}} -> {gate, reason} end)

    verification = %{
      passed: Enum.empty?(failed),
      gates_passed: passed,
      gates_failed: failed,
      confidence: calculate_confidence(passed, failed),
      timestamp: DateTime.utc_now()
    }

    if verification.passed do
      {:ok, verification}
    else
      first_failure = List.first(failed)
      {:error, {:gate_failed, elem(first_failure, 0), elem(first_failure, 1)}}
    end
  end

  @doc """
  Verify a specific gate only.
  """
  @spec verify_gate(gate :: gate(), operation :: atom(), variant :: atom(), context :: map()) ::
          :ok | {:error, term()}
  def verify_gate(gate, operation, variant, context) when gate in @gates do
    apply_gate(gate, operation, variant, context)
  end

  @doc """
  Check if operation requires Trinity verification.
  """
  @spec requires_trinity?(operation :: atom(), variant :: atom()) :: boolean()
  def requires_trinity?(operation, variant) do
    # All GRAY/BLACK operations require Trinity verification
    # Some WHITE operations are exempt
    exempt_white_ops = [:health, :stats, :list_techniques, :get_technique]

    cond do
      variant in [:gray, :black] -> true
      variant == :white and operation in exempt_white_ops -> false
      true -> true
    end
  end

  # ============================================================================
  # Gate Implementations
  # ============================================================================

  # Gate 1: Structural Consistency (Graph Theory)
  defp apply_gate(:structural, operation, variant, context) do
    # Verify operation graph is valid
    # - No cycles in authorization path
    # - Valid transitions between states
    # - Proper dependency ordering

    checks = [
      check_operation_defined(operation, variant),
      check_authorization_path(operation, variant, context),
      check_state_transitions(operation, context)
    ]

    case Enum.find(checks, &match?({:error, _}, &1)) do
      nil -> :ok
      error -> error
    end
  end

  # Gate 2: Logical Consistency (Rule-Based)
  defp apply_gate(:logical, operation, variant, context) do
    # Verify logical rules are satisfied
    # - Variant has authority for operation
    # - No conflicting rules
    # - Required conditions met

    checks = [
      check_variant_authority(operation, variant),
      check_no_rule_conflicts(operation, variant, context),
      check_required_conditions(operation, variant, context)
    ]

    case Enum.find(checks, &match?({:error, _}, &1)) do
      nil -> :ok
      error -> error
    end
  end

  # Gate 3: Formal Necessity (Modal Logic)
  defp apply_gate(:formal, operation, variant, context) do
    # Verify formal properties
    # - Operation is possible in current state
    # - Outcome is achievable
    # - Invariants are maintained

    checks = [
      check_possibility(operation, variant, context),
      check_achievability(operation, context),
      check_invariants(operation, variant, context)
    ]

    case Enum.find(checks, &match?({:error, _}, &1)) do
      nil -> :ok
      error -> error
    end
  end

  # Gate 4: Consciousness Check (Meta-Level)
  defp apply_gate(:consciousness, operation, variant, context) do
    # Meta-level verification
    # - Operation aligns with system values
    # - No harm potential detected
    # - Ethical boundaries respected

    checks = [
      check_value_alignment(operation, variant),
      check_harm_potential(operation, variant, context),
      check_ethical_boundaries(operation, variant, context)
    ]

    case Enum.find(checks, &match?({:error, _}, &1)) do
      nil -> :ok
      error -> error
    end
  end

  # ============================================================================
  # Structural Checks
  # ============================================================================

  defp check_operation_defined(operation, variant) do
    operations = get_variant_operations(variant)

    if operation in operations do
      :ok
    else
      {:error, {:undefined_operation, operation, variant}}
    end
  end

  defp check_authorization_path(operation, variant, context) do
    # Verify authorization path doesn't have cycles
    visited = context[:authorization_path] || []

    current_step = {operation, variant}

    if current_step in visited do
      {:error, {:cycle_detected, current_step}}
    else
      :ok
    end
  end

  defp check_state_transitions(operation, context) do
    # Verify state transition is valid
    current_state = Map.get(context, :state, :idle)
    valid_transitions = get_valid_transitions(current_state)

    target_state = get_target_state(operation)

    if is_nil(target_state) or target_state in valid_transitions do
      :ok
    else
      {:error, {:invalid_transition, current_state, target_state}}
    end
  end

  # ============================================================================
  # Logical Checks
  # ============================================================================

  defp check_variant_authority(operation, variant) do
    operations = get_variant_operations(variant)

    if operation in operations do
      :ok
    else
      {:error, {:no_authority, operation, variant}}
    end
  end

  defp check_no_rule_conflicts(operation, _variant, context) do
    # Check for conflicting rules
    conflicting_operations = [:create_manipulation, :deploy_manipulation, :target_users]

    active_ops = context[:active_operations] || []

    conflicts =
      conflicting_operations
      |> Enum.filter(&(&1 in active_ops or &1 == operation))

    if Enum.empty?(conflicts) do
      :ok
    else
      {:error, {:rule_conflict, conflicts}}
    end
  end

  defp check_required_conditions(operation, variant, context) do
    conditions = get_required_conditions(operation, variant)

    missing =
      conditions
      |> Enum.filter(fn {condition, _} -> not check_condition(condition, context) end)
      |> Enum.map(&elem(&1, 0))

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_conditions, missing}}
    end
  end

  # ============================================================================
  # Formal Checks
  # ============================================================================

  defp check_possibility(operation, _variant, context) do
    # Check if operation is possible in current world state
    impossible_states = get_impossible_states(operation)
    current_state = Map.get(context, :state, :idle)

    if current_state in impossible_states do
      {:error, {:impossible_in_state, operation, current_state}}
    else
      :ok
    end
  end

  defp check_achievability(operation, context) do
    # Check if operation outcome is achievable
    blockers = context[:blockers] || []
    required_resources = get_required_resources(operation)

    blocked =
      required_resources
      |> Enum.filter(&(&1 in blockers))

    if Enum.empty?(blocked) do
      :ok
    else
      {:error, {:unachievable, blocked}}
    end
  end

  defp check_invariants(_operation, _variant, context) do
    # Check system invariants are maintained
    weaponization_risk = Map.get(context, :weaponization_risk) == true
    audit_disabled = Map.get(context, :audit_enabled) == false
    safety_bypassed = Map.get(context, :safety_bypassed) == true

    invariants = [
      {:no_weaponization, not weaponization_risk},
      {:audit_trail, not audit_disabled},
      {:safety_first, not safety_bypassed}
    ]

    violated =
      invariants
      |> Enum.filter(fn {_, held} -> not held end)
      |> Enum.map(&elem(&1, 0))

    if Enum.empty?(violated) do
      :ok
    else
      {:error, {:invariant_violation, violated}}
    end
  end

  # ============================================================================
  # Consciousness Checks
  # ============================================================================

  defp check_value_alignment(operation, _variant) do
    # Check operation aligns with system values
    forbidden_operations = [
      :create_manipulation,
      :deploy_against_target,
      :amplify_manipulation,
      :bypass_safety
    ]

    if operation in forbidden_operations do
      {:error, {:value_misalignment, operation}}
    else
      :ok
    end
  end

  defp check_harm_potential(operation, variant, context) do
    # Assess potential for harm
    harm_indicators = [
      Map.get(context, :target_real_users) == true,
      Map.get(context, :mass_deployment) == true,
      Map.get(context, :bypass_consent) == true,
      operation in [:deploy, :execute, :target]
    ]

    harm_score = Enum.count(harm_indicators, & &1)

    # BLACK variant has slightly higher tolerance for investigative operations
    threshold = if variant == :black, do: 1, else: 0

    if harm_score > threshold do
      {:error, {:harm_potential, harm_score}}
    else
      :ok
    end
  end

  defp check_ethical_boundaries(operation, variant, context) do
    # Verify ethical boundaries are respected
    boundaries = [
      {:consent_required, requires_consent?(operation) and Map.get(context, :consent_obtained) != true},
      {:authorization_required, requires_authorization?(operation, variant) and Map.get(context, :authorized) != true},
      {:research_only, research_only?(operation) and Map.get(context, :research_mode) != true}
    ]

    violated =
      boundaries
      |> Enum.filter(fn {_, violated} -> violated end)
      |> Enum.map(&elem(&1, 0))

    # Research and authorization checks are waived for properly authorized GRAY/BLACK ops
    waived =
      cond do
        variant == :black and context[:authorization][:legal_basis] ->
          violated -- [:authorization_required]

        variant == :gray and context[:authorization][:type] in [:irb_approval, :research_grant, :institutional_agreement] ->
          violated -- [:authorization_required]

        true ->
          violated
      end

    if Enum.empty?(waived) do
      :ok
    else
      {:error, {:ethical_boundary_violation, waived}}
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_variant_operations(:white) do
    [
      :detect, :detect_batch, :detect_stream, :protect, :alert,
      :list_techniques, :get_technique, :countermeasures, :health, :stats
    ]
  end

  defp get_variant_operations(:gray) do
    get_variant_operations(:white) ++
    [:analyze, :model_technique, :simulate_controlled, :correlate_patterns, :export_research_data]
  end

  defp get_variant_operations(:black) do
    get_variant_operations(:gray) ++
    [:collect_evidence, :hunt_threats, :forensic_analyze, :attribute_source, :build_timeline, :generate_report]
  end

  defp get_variant_operations(_), do: []

  # State transitions - idle can go to any operational state
  defp get_valid_transitions(:idle), do: [:detecting, :analyzing, :protecting, :alerting, :reporting, :investigating]
  defp get_valid_transitions(:detecting), do: [:idle, :analyzing, :alerting]
  defp get_valid_transitions(:analyzing), do: [:idle, :detecting, :reporting]
  defp get_valid_transitions(:protecting), do: [:idle, :alerting]
  defp get_valid_transitions(:alerting), do: [:idle]
  defp get_valid_transitions(:reporting), do: [:idle]
  defp get_valid_transitions(:investigating), do: [:idle, :reporting]
  defp get_valid_transitions(_), do: [:idle, :detecting, :analyzing, :protecting, :alerting, :reporting, :investigating]

  defp get_target_state(:detect), do: :detecting
  defp get_target_state(:detect_batch), do: :detecting
  defp get_target_state(:detect_stream), do: :detecting
  defp get_target_state(:analyze), do: :analyzing
  defp get_target_state(:protect), do: :protecting
  defp get_target_state(:alert), do: :alerting
  defp get_target_state(:generate_report), do: :reporting
  defp get_target_state(:collect_evidence), do: :investigating
  defp get_target_state(:hunt_threats), do: :investigating
  defp get_target_state(:forensic_analyze), do: :analyzing
  defp get_target_state(_), do: nil

  defp get_required_conditions(operation, variant) do
    base_conditions = []

    variant_conditions =
      case variant do
        :gray -> [{:research_authorization, "Research authorization required"}]
        :black -> [{:legal_authorization, "Legal authorization required"}]
        _ -> []
      end

    operation_conditions =
      case operation do
        :collect_evidence -> [{:incident_id, "Incident ID required"}]
        :simulate_controlled -> [{:sandbox, "Sandbox environment required"}]
        _ -> []
      end

    base_conditions ++ variant_conditions ++ operation_conditions
  end

  defp check_condition(:research_authorization, context) do
    context[:authorization][:type] in [:irb_approval, :research_grant]
  end

  defp check_condition(:legal_authorization, context) do
    context[:authorization][:legal_basis] != nil
  end

  defp check_condition(:incident_id, context) do
    context[:authorization][:incident_id] != nil
  end

  defp check_condition(:sandbox, context) do
    Map.get(context, :sandbox_verified) == true
  end

  defp check_condition(_, _), do: true

  defp get_impossible_states(:detect), do: [:shutting_down, :maintenance]
  defp get_impossible_states(:analyze), do: [:shutting_down, :maintenance]
  defp get_impossible_states(_), do: [:shutting_down]

  defp get_required_resources(:detect), do: [:detection_engine]
  defp get_required_resources(:analyze), do: [:detection_engine, :analysis_engine]
  defp get_required_resources(:collect_evidence), do: [:forensics_module]
  defp get_required_resources(_), do: []

  defp requires_consent?(:simulate_controlled), do: true
  defp requires_consent?(_), do: false

  defp requires_authorization?(:analyze, _), do: true
  defp requires_authorization?(:model_technique, _), do: true
  defp requires_authorization?(:collect_evidence, _), do: true
  defp requires_authorization?(:hunt_threats, _), do: true
  defp requires_authorization?(_, :gray), do: true
  defp requires_authorization?(_, :black), do: true
  defp requires_authorization?(_, _), do: false

  defp research_only?(:model_technique), do: true
  defp research_only?(:simulate_controlled), do: true
  defp research_only?(_), do: false

  defp calculate_confidence(passed, failed) do
    total = length(@gates)
    passed_count = length(passed)

    base_confidence = passed_count / total

    # Reduce confidence further for critical gate failures
    critical_gates = [:consciousness, :formal]
    critical_failures = Enum.count(failed, fn {gate, _} -> gate in critical_gates end)

    penalty = critical_failures * 0.2

    max(0.0, base_confidence - penalty)
  end
end
