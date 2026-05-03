defmodule Prismatic.DecisionPipeline.Adapters.BifurcationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.Adapters.Bifurcation

  defp bifurcation_input(opts \\ []) do
    %{
      domain: :bifurcation,
      decision_case_id: Keyword.get(opts, :id, "bif-001"),
      trajectory_analysis:
        Keyword.get(opts, :trajectory, %{
          trajectory_coherence: 0.75,
          decision_confidence_trend: :stable,
          branching_intensity: 0.3,
          critical_decisions: [],
          future_uncertainty: 0.2
        }),
      stability_analysis:
        Keyword.get(opts, :stability, %{
          is_stable: true,
          stability_margin: 0.4,
          eigenvalues: [],
          dominant_eigenvalue: nil
        }),
      branching_scenarios:
        Keyword.get(opts, :scenarios, [
          %{scenario_id: "s1", probability: 0.7, uncertainty: 0.2},
          %{scenario_id: "s2", probability: 0.3, uncertainty: 0.4}
        ]),
      complexity_metrics:
        Keyword.get(opts, :complexity, %{
          option_count: 3,
          information_entropy: 1.58,
          overall_complexity: 0.4
        })
    }
  end

  describe "build_signals/4" do
    test "stable system produces supports signal" do
      signals = Bifurcation.build_signals(nil, %{is_stable: true, stability_margin: 0.5}, nil, nil)
      sig = Enum.find(signals, &(&1.category == :stability))
      assert sig.direction == :supports
      assert sig.strength == 0.5
    end

    test "unstable system produces refutes signal" do
      signals = Bifurcation.build_signals(nil, %{is_stable: false, stability_margin: 0.05}, nil, nil)
      sig = Enum.find(signals, &(&1.category == :stability))
      assert sig.direction == :refutes
      assert sig.strength >= 0.9
    end

    test "low coherence trajectory produces refutes signal" do
      signals = Bifurcation.build_signals(%{trajectory_coherence: 0.3}, nil, nil, nil)
      sig = Enum.find(signals, &(&1.category == :coherence))
      assert sig.direction == :refutes
    end

    test "high coherence trajectory produces supports signal" do
      signals = Bifurcation.build_signals(%{trajectory_coherence: 0.85}, nil, nil, nil)
      sig = Enum.find(signals, &(&1.category == :coherence))
      assert sig.direction == :supports
    end

    test "high branching intensity produces refutes signal" do
      signals = Bifurcation.build_signals(%{branching_intensity: 0.8}, nil, nil, nil)
      sig = Enum.find(signals, &(&1.category == :branching))
      assert sig.direction == :refutes
      assert sig.strength == 0.8
    end

    test "high-uncertainty scenarios produce divergence signal" do
      scenarios = [
        %{scenario_id: "s1", probability: 0.5, uncertainty: 0.6},
        %{scenario_id: "s2", probability: 0.5, uncertainty: 0.4}
      ]

      signals = Bifurcation.build_signals(nil, nil, scenarios, nil)
      sig = Enum.find(signals, &(&1.category == :divergence))
      assert sig.direction == :refutes
      assert sig.strength == 0.6
    end

    test "high complexity produces refutes signal" do
      signals = Bifurcation.build_signals(nil, nil, nil, %{overall_complexity: 0.85})
      sig = Enum.find(signals, &(&1.category == :complexity))
      assert sig.direction == :refutes
    end

    test "all-nil inputs produce empty signal list" do
      assert Bifurcation.build_signals(nil, nil, nil, nil) == []
    end
  end

  describe "score_via_pipeline/2" do
    test "returns ok with decision, stability_report, and recommendation" do
      assert {:ok, result} = Bifurcation.score_via_pipeline(bifurcation_input())
      assert %Decision{} = result.decision
      assert is_map(result.stability_report)
      assert is_map(result.recommendation)
    end

    test "stable + coherent + low complexity drives proceed verdict" do
      input =
        bifurcation_input(
          stability: %{is_stable: true, stability_margin: 0.7},
          trajectory: %{trajectory_coherence: 0.9, branching_intensity: 0.1, future_uncertainty: 0.1, decision_confidence_trend: :increasing, critical_decisions: []},
          complexity: %{option_count: 2, information_entropy: 1.0, overall_complexity: 0.2},
          scenarios: [%{scenario_id: "s1", probability: 0.95, uncertainty: 0.05}]
        )

      assert {:ok, %{recommendation: rec}} = Bifurcation.score_via_pipeline(input)
      assert rec.verdict in ~w(proceed proceed_with_conditions)
    end

    test "unstable + high complexity drives escalate or halt" do
      input =
        bifurcation_input(
          stability: %{is_stable: false, stability_margin: 0.05},
          trajectory: %{trajectory_coherence: 0.3, branching_intensity: 0.9, future_uncertainty: 0.8, decision_confidence_trend: :decreasing, critical_decisions: []},
          complexity: %{option_count: 12, information_entropy: 3.58, overall_complexity: 0.9},
          scenarios: [
            %{scenario_id: "s1", probability: 0.4, uncertainty: 0.6},
            %{scenario_id: "s2", probability: 0.3, uncertainty: 0.7},
            %{scenario_id: "s3", probability: 0.3, uncertainty: 0.7}
          ]
        )

      assert {:ok, %{recommendation: rec, stability_report: report}} =
               Bifurcation.score_via_pipeline(input)

      assert rec.verdict in ~w(escalate halt caution)
      assert report.is_stable == false
      assert report.near_bifurcation == true
    end

    test "envelope confidence and uncertainty stored on metadata for audit" do
      input =
        bifurcation_input()
        |> Map.put(:envelope, %{
          confidence: 0.82,
          uncertainty: 0.12,
          uncertainty_sources: ["eigenvalue_approximation"]
        })

      assert {:ok, %{decision: decision}} = Bifurcation.score_via_pipeline(input)
      assert decision.metadata.bifurcation_envelope.confidence == 0.82
      assert decision.metadata.bifurcation_envelope.uncertainty == 0.12
      assert "eigenvalue_approximation" in decision.metadata.bifurcation_envelope.uncertainty_sources
    end

    test "telemetry source is :bifurcation_adapter" do
      handler_id = "bif-source-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision, :complete],
        fn _, _, metadata, _ -> send(test_pid, {:source, metadata.source}) end,
        nil
      )

      try do
        {:ok, _} = Bifurcation.score_via_pipeline(bifurcation_input())
        assert_received {:source, :bifurcation_adapter}
      after
        :telemetry.detach(handler_id)
      end
    end

    test "stability_report flags near_bifurcation when margin < 0.15" do
      input = bifurcation_input(stability: %{is_stable: true, stability_margin: 0.1})

      assert {:ok, %{stability_report: report}} = Bifurcation.score_via_pipeline(input)
      assert report.near_bifurcation == true
    end
  end
end
