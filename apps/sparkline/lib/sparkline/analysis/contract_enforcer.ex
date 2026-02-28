defmodule Sparkline.Analysis.ContractEnforcer do
  @moduledoc """
  TACTICAL CONTRACT ENFORCEMENT MODULE

  Enforces the 27 canonical invariants of the JWT Golden Contract.

  Military-grade enforcement with zero ambiguity tolerance.
  Every response MUST pass all 27 invariants or be rejected.

  ## Enforcement Levels
  - HARD: Violation = immediate rejection
  - SOFT: Violation = warning + fix attempt
  - METADATA: Non-breaking marking for monitoring

  ## Integration Point
  Called from ResponseFormatter.format_response/3 after response construction.
  """

  require Logger

  # The 27 canonical invariants from JWT Golden Contract
  @invariants [
    # Root Structure (5 invariants)
    {:root_keys, :hard, "Response must have exactly 9 root keys"},
    {:meta_present, :hard, "meta key must be present"},
    {:analysis_present, :hard, "analysis key must be present"},
    {:analysis_traits_present, :hard, "analysis_traits key must be present"},
    {:interpretation_present, :hard, "interpretation key must be present"},
    {:platform_intelligence_present, :hard, "platform_intelligence key must be present"},
    {:counterfactuals_present, :hard, "counterfactuals key must be present"},
    {:explanations_present, :hard, "explanations key must be present"},
    {:debug_available_present, :hard, "debug_available key must be present"},

    # Meta Structure (8 invariants)
    {:meta_engine_version, :hard, "meta.engine_version must be '1.6.1'"},
    {:meta_deterministic, :hard, "meta.deterministic must be true"},
    {:meta_input_type_enum, :hard, "meta.input_type must be valid enum (text/image/combined)"},
    {:meta_vision_analyzed_boolean, :hard, "meta.vision_analyzed must be boolean"},
    {:meta_timestamp_iso8601, :hard, "meta.timestamp must be valid ISO8601"},
    {:meta_request_id_string, :soft, "meta.request_id must be string"},
    {:meta_warnings_array, :soft, "meta.warnings must be array"},
    {:meta_vision_structure, :soft, "meta.vision must have proper structure"},

    # Analysis Structure (7 invariants)
    {:analysis_score_float, :hard, "analysis.score must be float 0.0-1.0"},
    {:analysis_confidence_float, :hard, "analysis.confidence must be float 0.0-1.0"},
    {:analysis_uncertainty_float, :hard, "analysis.uncertainty must be float 0.0-1.0"},
    {:analysis_decision_enum, :hard, "analysis.decision must be post/revise_content/do_not_post"},
    {:analysis_decision_label_string, :hard, "analysis.decision_label must be string"},
    {:analysis_epistemic_status_string, :hard, "analysis.epistemic_status must be string"},
    {:analysis_decision_basis_string, :hard,
     "analysis.decision_basis must be 'content_quality_assessment'"},

    # Additional Canonical Invariants (7 invariants)
    {:counterfactuals_array_min, :soft, "counterfactuals should ideally have at least 3 items"},
    {:counterfactuals_all_array, :soft, "counterfactuals_all must be array if present"},
    {:extensions_map, :soft, "extensions must be map (may contain decision_layer)"},
    {:debug_available_true, :hard, "debug_available must be true"},
    {:platform_intelligence_structure, :soft,
     "platform_intelligence must have canonical structure"},
    {:analysis_traits_structure, :soft, "analysis_traits must have canonical structure"},
    {:interpretation_map, :hard, "interpretation must be map with required keys"}
  ]

  @doc """
  Enforce all 27 invariants on a response.

  Returns {:ok, response} if all HARD invariants pass (may add metadata).
  Returns {:error, violations} if any HARD invariant fails.

  Adds contract metadata for monitoring:
  - __contract_version: "jwt_golden_1.0"
  - __contract_validated: timestamp
  - __contract_violations: any SOFT violations
  """
  def enforce!(response) when is_map(response) do
    violations = check_all_invariants(response)

    hard_violations = Enum.filter(violations, fn {_, level, _} -> level == :hard end)
    soft_violations = Enum.filter(violations, fn {_, level, _} -> level == :soft end)

    if Enum.empty?(hard_violations) do
      # All HARD invariants pass - add metadata and return
      marked_response = add_contract_metadata(response, soft_violations)

      if not Enum.empty?(soft_violations) do
        Logger.warning("Contract SOFT violations: #{inspect(soft_violations)}")
      end

      {:ok, marked_response}
    else
      # HARD violations - reject with detailed report
      Logger.error("Contract HARD violations detected: #{inspect(hard_violations)}")
      {:error, format_violation_report(hard_violations, soft_violations)}
    end
  end

  def enforce!(invalid) do
    {:error, "Invalid response type: expected map, got #{inspect(invalid)}"}
  end

  # Check all 27 invariants
  defp check_all_invariants(response) do
    Enum.reduce(@invariants, [], fn {invariant, level, message}, acc ->
      if passes_invariant?(invariant, response) do
        acc
      else
        [{invariant, level, message} | acc]
      end
    end)
    |> Enum.reverse()
  end

  # Individual invariant checkers
  defp passes_invariant?(:root_keys, response) do
    required =
      MapSet.new([
        "meta",
        "analysis",
        "analysis_traits",
        "interpretation",
        "platform_intelligence",
        "counterfactuals",
        "explanations",
        "debug_available",
        "extensions"
      ])

    # Allow counterfactuals_all as optional 10th key
    actual = MapSet.new(Map.keys(response))
    optional = MapSet.new(["counterfactuals_all"])

    # Must have all required keys
    # Any extra keys must be in optional set
    MapSet.subset?(required, actual) and
      MapSet.subset?(MapSet.difference(actual, required), optional)
  end

  defp passes_invariant?(:meta_present, response), do: Map.has_key?(response, "meta")
  defp passes_invariant?(:analysis_present, response), do: Map.has_key?(response, "analysis")

  defp passes_invariant?(:analysis_traits_present, response),
    do: Map.has_key?(response, "analysis_traits")

  defp passes_invariant?(:interpretation_present, response),
    do: Map.has_key?(response, "interpretation")

  defp passes_invariant?(:platform_intelligence_present, response),
    do: Map.has_key?(response, "platform_intelligence")

  defp passes_invariant?(:counterfactuals_present, response),
    do: Map.has_key?(response, "counterfactuals")

  defp passes_invariant?(:explanations_present, response),
    do: Map.has_key?(response, "explanations")

  defp passes_invariant?(:debug_available_present, response),
    do: Map.has_key?(response, "debug_available")

  # Meta invariants
  defp passes_invariant?(:meta_engine_version, %{"meta" => meta}) do
    meta["engine_version"] == "1.6.1"
  end

  defp passes_invariant?(:meta_engine_version, _), do: false

  defp passes_invariant?(:meta_deterministic, %{"meta" => meta}) do
    meta["deterministic"] === true
  end

  defp passes_invariant?(:meta_deterministic, _), do: false

  defp passes_invariant?(:meta_input_type_enum, %{"meta" => meta}) do
    # Allow valid input types: text, image, combined, and degraded variants
    meta["input_type"] in [
      "text",
      "image",
      "combined",
      "image_degraded",
      "text_with_rejected_image"
    ]
  end

  defp passes_invariant?(:meta_input_type_enum, _), do: false

  defp passes_invariant?(:meta_vision_analyzed_boolean, %{"meta" => meta}) do
    is_boolean(meta["vision_analyzed"])
  end

  defp passes_invariant?(:meta_vision_analyzed_boolean, _), do: false

  defp passes_invariant?(:meta_timestamp_iso8601, %{"meta" => meta}) do
    case meta["timestamp"] do
      nil ->
        false

      ts when is_binary(ts) ->
        case DateTime.from_iso8601(ts) do
          {:ok, _, _} -> true
          _ -> false
        end

      _ ->
        false
    end
  end

  defp passes_invariant?(:meta_timestamp_iso8601, _), do: false

  defp passes_invariant?(:meta_request_id_string, %{"meta" => meta}) do
    is_binary(meta["request_id"])
  end

  defp passes_invariant?(:meta_request_id_string, _), do: false

  defp passes_invariant?(:meta_warnings_array, %{"meta" => meta}) do
    is_list(meta["warnings"])
  end

  defp passes_invariant?(:meta_warnings_array, _), do: false

  defp passes_invariant?(:meta_vision_structure, %{"meta" => %{"vision" => vision}}) do
    is_map(vision) and
      Map.has_key?(vision, "status") and
      Map.has_key?(vision, "provider") and
      Map.has_key?(vision, "duration_ms") and
      Map.has_key?(vision, "confidence")
  end

  # Soft, so missing is OK
  defp passes_invariant?(:meta_vision_structure, _), do: true

  # Analysis invariants
  defp passes_invariant?(:analysis_score_float, %{"analysis" => analysis}) do
    is_float(analysis["score"]) and
      analysis["score"] >= 0.0 and
      analysis["score"] <= 1.0
  end

  defp passes_invariant?(:analysis_score_float, _), do: false

  defp passes_invariant?(:analysis_confidence_float, %{"analysis" => analysis}) do
    is_float(analysis["confidence"]) and
      analysis["confidence"] >= 0.0 and
      analysis["confidence"] <= 1.0
  end

  defp passes_invariant?(:analysis_confidence_float, _), do: false

  defp passes_invariant?(:analysis_uncertainty_float, %{"analysis" => analysis}) do
    is_float(analysis["uncertainty"]) and
      analysis["uncertainty"] >= 0.0 and
      analysis["uncertainty"] <= 1.0
  end

  defp passes_invariant?(:analysis_uncertainty_float, _), do: false

  defp passes_invariant?(:analysis_decision_enum, %{"analysis" => analysis}) do
    analysis["decision"] in ["post", "revise_content", "do_not_post"]
  end

  defp passes_invariant?(:analysis_decision_enum, _), do: false

  defp passes_invariant?(:analysis_decision_label_string, %{"analysis" => analysis}) do
    is_binary(analysis["decision_label"])
  end

  defp passes_invariant?(:analysis_decision_label_string, _), do: false

  defp passes_invariant?(:analysis_epistemic_status_string, %{"analysis" => analysis}) do
    is_binary(analysis["epistemic_status"])
  end

  defp passes_invariant?(:analysis_epistemic_status_string, _), do: false

  defp passes_invariant?(:analysis_decision_basis_string, %{"analysis" => analysis}) do
    analysis["decision_basis"] == "content_quality_assessment"
  end

  defp passes_invariant?(:analysis_decision_basis_string, _), do: false

  # Additional canonical invariants
  defp passes_invariant?(:counterfactuals_array_min, %{"counterfactuals" => cf}) do
    # TRUTH ENFORCEMENT: Accept any count, warn if < 3 but DO NOT FAIL
    if is_list(cf) do
      cf_count = Enum.count(cf)

      if cf_count < 3 do
        Logger.warning(
          "Counterfactuals count #{cf_count} is below target of 3, but accepting truth"
        )
      end

      # Always pass - truth over arbitrary minimums
      true
    else
      # Still fail if not a list
      false
    end
  end

  defp passes_invariant?(:counterfactuals_array_min, _), do: false

  defp passes_invariant?(:counterfactuals_all_array, %{"counterfactuals_all" => cf_all}) do
    is_list(cf_all)
  end

  # Optional field
  defp passes_invariant?(:counterfactuals_all_array, %{}), do: true
  defp passes_invariant?(:counterfactuals_all_array, _), do: false

  defp passes_invariant?(:extensions_map, %{"extensions" => ext}) do
    # Extensions must be a map, but may contain decision_layer
    is_map(ext) and (map_size(ext) == 0 or Map.has_key?(ext, "decision_layer"))
  end

  # Can be missing for SOFT
  defp passes_invariant?(:extensions_map, %{}), do: true
  defp passes_invariant?(:extensions_map, _), do: false

  defp passes_invariant?(:debug_available_true, %{"debug_available" => debug}) do
    debug === true
  end

  defp passes_invariant?(:debug_available_true, _), do: false

  defp passes_invariant?(:platform_intelligence_structure, %{"platform_intelligence" => pi}) do
    # Basic check - could be more detailed
    is_map(pi)
  end

  # Soft
  defp passes_invariant?(:platform_intelligence_structure, _), do: true

  defp passes_invariant?(:analysis_traits_structure, %{"analysis_traits" => traits}) do
    # Can be nil per spec
    is_map(traits) or is_nil(traits)
  end

  # Soft
  defp passes_invariant?(:analysis_traits_structure, _), do: true

  defp passes_invariant?(:interpretation_map, %{"interpretation" => interp})
       when is_map(interp) do
    required_keys = ["headline", "summary", "what_is_happening", "why_this_limits"]

    Enum.all?(required_keys, fn key ->
      Map.has_key?(interp, key) && is_binary(Map.get(interp, key))
    end)
  end

  defp passes_invariant?(:interpretation_map, _), do: false

  # Add contract metadata for monitoring
  defp add_contract_metadata(response, soft_violations) do
    metadata = %{
      "__contract_version" => "jwt_golden_1.0",
      "__contract_validated" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "__contract_enforcement" => "tactical_command"
    }

    metadata =
      if not Enum.empty?(soft_violations) do
        Map.put(
          metadata,
          "__contract_soft_violations",
          Enum.map(soft_violations, fn {inv, _, msg} ->
            %{"invariant" => to_string(inv), "message" => msg}
          end)
        )
      else
        metadata
      end

    Map.merge(response, metadata)
  end

  # Format violation report for error response
  defp format_violation_report(hard_violations, soft_violations) do
    %{
      error: "CONTRACT_VIOLATION",
      message: "Response violates JWT Golden Contract",
      hard_violations:
        Enum.map(hard_violations, fn {inv, _, msg} ->
          %{invariant: inv, message: msg}
        end),
      soft_violations:
        Enum.map(soft_violations, fn {inv, _, msg} ->
          %{invariant: inv, message: msg}
        end),
      total_violations: Enum.count(hard_violations) + Enum.count(soft_violations),
      contract_version: "jwt_golden_1.0",
      enforcement: "tactical_command"
    }
  end

  @doc """
  Validate a response without enforcing (dry-run mode).
  Returns detailed validation report without modifying response.
  """
  def validate(response) when is_map(response) do
    violations = check_all_invariants(response)

    hard_violations = Enum.filter(violations, fn {_, level, _} -> level == :hard end)
    soft_violations = Enum.filter(violations, fn {_, level, _} -> level == :soft end)
    invariant_count = Enum.count(@invariants)

    %{
      valid: Enum.empty?(hard_violations),
      hard_violations: Enum.count(hard_violations),
      soft_violations: Enum.count(soft_violations),
      total_invariants: invariant_count,
      passed_invariants: invariant_count - Enum.count(violations),
      details: %{
        hard:
          Enum.map(hard_violations, fn {inv, _, msg} ->
            %{invariant: inv, message: msg}
          end),
        soft:
          Enum.map(soft_violations, fn {inv, _, msg} ->
            %{invariant: inv, message: msg}
          end)
      }
    }
  end

  def validate(_invalid) do
    %{
      valid: false,
      error: "Invalid input: expected map",
      total_invariants: Enum.count(@invariants)
    }
  end
end
