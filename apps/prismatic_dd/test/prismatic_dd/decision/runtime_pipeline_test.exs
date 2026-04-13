defmodule PrismaticDd.Decision.RuntimePipelineTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.RuntimePipeline

  # ---------------------------------------------------------------------------
  # Test Helpers
  # ---------------------------------------------------------------------------

  defp build_valid_input(overrides \\ %{}) do
    Map.merge(
      %{
        raw_inputs: [
          %{type: :text, content: "Company has clean legal record and strong compliance.", origin: "report"},
          %{type: :structured, content: %{"revenue" => 1_000_000, "year" => 2025}, origin: "financials"}
        ],
        actors: [%{id: "ceo", name: "John Doe", type: "executive"}],
        case_metadata: %{
          subject_type: "company",
          subject_id: "comp_123",
          subject_name: "ACME Corp"
        },
        options: []
      },
      overrides
    )
  end

  defp build_minimal_input do
    %{
      raw_inputs: [%{type: :text, content: "Minimal test data.", origin: "test"}],
      actors: [%{id: "actor_min", name: "Minimal Actor", type: "person"}],
      case_metadata: %{subject_type: "company", subject_id: "test_1", subject_name: "Test Co"},
      options: []
    }
  end

  # ---------------------------------------------------------------------------
  # stages/0
  # ---------------------------------------------------------------------------

  describe "stages/0" do
    test "returns all 10 stages in order" do
      stages = RuntimePipeline.stages()
      assert length(stages) == 10
      assert hd(stages) == :normalize
      assert List.last(stages) == :explain
    end

    test "contains all expected stage names" do
      stages = RuntimePipeline.stages()

      expected = [
        :normalize,
        :analyze_signals,
        :assess_sources,
        :detect_anomalies,
        :profile_actors,
        :score,
        :estimate_uncertainty,
        :evaluate_hypotheses,
        :recommend,
        :explain
      ]

      assert stages == expected
    end
  end

  # ---------------------------------------------------------------------------
  # validate_input/1
  # ---------------------------------------------------------------------------

  describe "validate_input/1" do
    test "returns :ok for valid input" do
      input = build_valid_input()
      assert :ok = RuntimePipeline.validate_input(input)
    end

    test "returns errors for empty map" do
      assert {:error, errors} = RuntimePipeline.validate_input(%{})
      assert is_list(errors)
      assert length(errors) == 3
      assert Enum.any?(errors, &String.contains?(&1, "raw_inputs"))
      assert Enum.any?(errors, &String.contains?(&1, "actors"))
      assert Enum.any?(errors, &String.contains?(&1, "case_metadata"))
    end

    test "returns error for non-map input" do
      assert {:error, ["Input must be a map"]} = RuntimePipeline.validate_input("not a map")
    end

    test "returns error for wrong type of raw_inputs" do
      input = %{raw_inputs: "not_a_list", actors: [], case_metadata: %{}}
      assert {:error, errors} = RuntimePipeline.validate_input(input)
      assert Enum.any?(errors, &String.contains?(&1, "raw_inputs"))
    end

    test "returns error for wrong type of case_metadata" do
      input = %{raw_inputs: [], actors: [], case_metadata: "not_a_map"}
      assert {:error, errors} = RuntimePipeline.validate_input(input)
      assert Enum.any?(errors, &String.contains?(&1, "case_metadata"))
    end
  end

  # ---------------------------------------------------------------------------
  # run/2 - full pipeline
  # ---------------------------------------------------------------------------

  describe "run/2" do
    test "executes full pipeline with valid input" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)

      # Verify all required output keys
      assert is_list(output.normalized_inputs)
      assert is_map(output.signal_analysis)
      assert is_map(output.source_assessment)
      assert is_map(output.anomaly_result)
      assert is_list(output.actor_profiles)
      assert is_map(output.scorecard)
      assert is_map(output.uncertainty)
      assert is_list(output.hypotheses)
      assert is_map(output.recommendation)
      assert is_map(output.explanation)
      assert is_float(output.decision_confidence)
      assert is_map(output.uncertainty_classification)
      assert is_list(output.risk_factors)
      assert is_list(output.reasoning_trace)
      assert is_map(output.telemetry)
    end

    test "executes with minimal input" do
      input = build_minimal_input()
      assert {:ok, output} = RuntimePipeline.run(input)
      assert is_float(output.decision_confidence)
    end

    test "decision confidence is bounded [0, 1]" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)
      assert output.decision_confidence >= 0.0 and output.decision_confidence <= 1.0
    end

    test "telemetry contains total duration and stage durations" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)

      assert is_integer(output.telemetry.total_duration_us)
      assert output.telemetry.total_duration_us > 0
      assert is_map(output.telemetry.stage_durations)

      # Each stage should have a duration entry
      for stage <- RuntimePipeline.stages() do
        assert Map.has_key?(output.telemetry.stage_durations, stage),
               "Missing stage duration for #{stage}"
      end
    end

    test "reasoning trace has entries for all 10 stages" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)

      assert length(output.reasoning_trace) == 10

      trace_stages = Enum.map(output.reasoning_trace, & &1.stage)
      assert trace_stages == RuntimePipeline.stages()

      for entry <- output.reasoning_trace do
        assert Map.has_key?(entry, :summary)
        assert Map.has_key?(entry, :duration_us)
        assert is_binary(entry.summary)
      end
    end

    test "returns error for invalid input" do
      assert {:error, _} = RuntimePipeline.run(%{})
    end

    test "skip_explanation option works" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input, skip_explanation: true)

      assert output.explanation.summary == "Explanation skipped"
    end

    test "normalizes all raw inputs" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)

      assert length(output.normalized_inputs) == length(input.raw_inputs)
    end

    test "uncertainty classification contains structured and unstructured" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)

      assert Map.has_key?(output.uncertainty_classification, :structured)
      assert Map.has_key?(output.uncertainty_classification, :unstructured)
      assert Map.has_key?(output.uncertainty_classification, :total_epistemic)
      assert Map.has_key?(output.uncertainty_classification, :total_aleatoric)
      assert Map.has_key?(output.uncertainty_classification, :reducibility)
    end
  end

  # ---------------------------------------------------------------------------
  # run_stage/3
  # ---------------------------------------------------------------------------

  describe "run_stage/3" do
    test "executes normalize stage in isolation" do
      context = %{raw_inputs: [%{type: :text, content: "Test data for normalization.", origin: "test"}]}
      assert {:ok, acc} = RuntimePipeline.run_stage(:normalize, context)
      assert is_list(acc.normalized_inputs)
      assert length(acc.normalized_inputs) == 1
    end

    test "returns error for unknown stage" do
      assert {:error, {:unknown_stage, :nonexistent}} =
               RuntimePipeline.run_stage(:nonexistent, %{})
    end

    test "executes analyze_signals stage with normalized inputs" do
      # First normalize, then analyze
      {:ok, acc} =
        RuntimePipeline.run_stage(:normalize, %{
          raw_inputs: [%{type: :text, content: "Revenue growth data.", origin: "report"}]
        })

      assert {:ok, result} = RuntimePipeline.run_stage(:analyze_signals, acc)
      assert is_map(result.signal_analysis)
    end

    test "records stage duration in accumulated context" do
      context = %{raw_inputs: [%{type: :text, content: "Test.", origin: "src"}]}
      assert {:ok, acc} = RuntimePipeline.run_stage(:normalize, context)
      assert Map.has_key?(acc.stage_durations, :normalize)
      assert acc.stage_durations.normalize >= 0
    end
  end

  # ---------------------------------------------------------------------------
  # Output structure verification
  # ---------------------------------------------------------------------------

  describe "output structure" do
    test "scorecard contains expected scoring fields" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)
      assert is_map(output.scorecard)
    end

    test "signal analysis contains all four metrics" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)

      sa = output.signal_analysis
      assert Map.has_key?(sa, :signal_strength)
      assert Map.has_key?(sa, :noise_contamination)
      assert Map.has_key?(sa, :narrative_coherence)
      assert Map.has_key?(sa, :manipulation_probability)
    end

    test "anomaly result contains required fields" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)

      ar = output.anomaly_result
      assert Map.has_key?(ar, :anomalies)
      assert Map.has_key?(ar, :anomaly_score)
      assert Map.has_key?(ar, :investigation_amplifiers)
      assert Map.has_key?(ar, :summary)
    end

    test "risk factors are sorted by severity descending" do
      input = build_valid_input()
      assert {:ok, output} = RuntimePipeline.run(input)

      if length(output.risk_factors) >= 2 do
        severities = Enum.map(output.risk_factors, &Map.get(&1, :severity, 0.0))
        assert severities == Enum.sort(severities, :desc)
      end
    end
  end
end
