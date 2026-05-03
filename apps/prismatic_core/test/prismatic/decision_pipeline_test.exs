defmodule Prismatic.DecisionPipelineTest do
  use ExUnit.Case, async: false

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline

  setup do
    test_pid = self()

    handler_id = "decision-pipeline-test-#{System.unique_integer([:positive])}"

    events = [
      [:prismatic, :decision, :start],
      [:prismatic, :decision, :stage, :start],
      [:prismatic, :decision, :stage, :stop],
      [:prismatic, :decision, :stage, :exception],
      [:prismatic, :decision, :complete]
    ]

    :telemetry.attach_many(
      handler_id,
      events,
      fn event, measurements, metadata, _config ->
        send(test_pid, {:telemetry, event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)
    {:ok, %{handler_id: handler_id}}
  end

  describe "run/2 — happy path" do
    test "returns ok with a fully-populated decision" do
      input = %{
        domain: :due_diligence,
        evidence: [
          %{category: :legal, direction: :supports, strength: 0.9},
          %{category: :financial, direction: :supports, strength: 0.8}
        ],
        signals: [
          %{category: :legal, direction: :supports, strength: 0.9},
          %{category: :financial, direction: :supports, strength: 0.8}
        ],
        hypotheses: [%{id: :h1, label: "proceed", prior: 0.5}]
      }

      assert {:ok, %Decision{} = decision} = DecisionPipeline.run(input)

      assert decision.normalized != %{}
      assert decision.features != %{}
      assert decision.reasoning != %{}
      assert decision.uncertainty != %{}
      assert decision.decision != nil
      assert decision.explanation != %{}
      assert decision.confidence >= 0.0 and decision.confidence <= 1.0
    end

    test "deterministic input yields deterministic output (modulo id and timestamps)" do
      input = %{
        signals: [%{category: :legal, direction: :supports, strength: 0.9}],
        hypotheses: [%{id: :h1, label: "proceed", prior: 0.5}]
      }

      {:ok, d1} = DecisionPipeline.run(input)
      {:ok, d2} = DecisionPipeline.run(input)

      assert d1.decision == d2.decision
      assert d1.confidence == d2.confidence
      assert d1.reasoning.contradiction_index == d2.reasoning.contradiction_index
    end
  end

  describe "run/2 — telemetry" do
    test "emits start, per-stage start/stop, and complete events" do
      input = %{
        signals: [%{category: :legal, direction: :supports, strength: 0.9}],
        hypotheses: [%{id: :h1, label: "proceed", prior: 0.5}]
      }

      assert {:ok, %Decision{} = decision} = DecisionPipeline.run(input)

      assert_received {:telemetry, [:prismatic, :decision, :start], _, %{decision_id: id}}
      assert id == decision.id

      for stage <- [
            :input_normalizer,
            :feature_extractor,
            :reasoning_engine,
            :uncertainty_engine,
            :decision_synthesizer,
            :explanation_engine
          ] do
        assert_received {:telemetry, [:prismatic, :decision, :stage, :start], _,
                         %{stage: ^stage, decision_id: ^id}}

        assert_received {:telemetry, [:prismatic, :decision, :stage, :stop],
                         %{duration: duration}, %{stage: ^stage}}

        assert is_integer(duration)
        assert duration >= 0
      end

      assert_received {:telemetry, [:prismatic, :decision, :complete],
                       %{duration: total, confidence: conf, error_count: 0},
                       %{decision_id: ^id, status: :ok}}

      assert is_integer(total) and total > 0
      assert conf == decision.confidence
    end

    test "emits complete with status: :error when a stage fails" do
      defmodule FailStage do
        @behaviour Prismatic.DecisionPipeline.Stage
        @impl true
        def name, do: :fail_stage
        @impl true
        def run(decision, _opts), do: {:error, decision, :synthetic_failure}
      end

      stages = [Prismatic.DecisionPipeline.InputNormalizer, FailStage]

      assert {:error, %Decision{errors: errors}} =
               DecisionPipeline.run(%{}, stages: stages)

      assert {:fail_stage, :synthetic_failure} in errors

      assert_received {:telemetry, [:prismatic, :decision, :complete],
                       %{error_count: 1}, %{status: :error}}
    end

    test "emits exception telemetry when stage raises" do
      defmodule RaiseStage do
        @behaviour Prismatic.DecisionPipeline.Stage
        @impl true
        def name, do: :raise_stage
        @impl true
        def run(_decision, _opts), do: raise "boom"
      end

      stages = [Prismatic.DecisionPipeline.InputNormalizer, RaiseStage]

      assert {:error, %Decision{errors: errors}} =
               DecisionPipeline.run(%{}, stages: stages)

      assert [{:raise_stage, {:exception, RuntimeError, "boom"}}] = errors

      assert_received {:telemetry, [:prismatic, :decision, :stage, :exception], _, %{stage: :raise_stage}}
    end
  end

  describe "run/2 — failure handling" do
    test "low confidence flags escalation but does not halt" do
      input = %{
        signals: [%{category: :legal, direction: :refutes, strength: 0.9}],
        hypotheses: [%{id: :h1, label: "proceed", prior: 0.2}]
      }

      assert {:ok, %Decision{} = decision} =
               DecisionPipeline.run(input, confidence_threshold: 0.9)

      assert decision.metadata.escalation? == true
      assert decision.decision in [:proceed, :proceed_with_conditions, :caution, :halt]
    end

    test "no hypotheses yields :insufficient_input verdict" do
      assert {:ok, %Decision{decision: :insufficient_input}} =
               DecisionPipeline.run(%{signals: [], hypotheses: []})
    end

    test "stage errors are captured on the partial decision" do
      defmodule CaptureStage do
        @behaviour Prismatic.DecisionPipeline.Stage
        @impl true
        def name, do: :capture
        @impl true
        def run(decision, _), do: {:error, decision, {:bad_signal, "missing data"}}
      end

      assert {:error, %Decision{errors: [{:capture, {:bad_signal, "missing data"}}]}} =
               DecisionPipeline.run(%{},
                 stages: [Prismatic.DecisionPipeline.InputNormalizer, CaptureStage]
               )
    end
  end

  describe "default_stages/0" do
    test "returns the canonical six stages in order" do
      assert DecisionPipeline.default_stages() == [
               Prismatic.DecisionPipeline.InputNormalizer,
               Prismatic.DecisionPipeline.FeatureExtractor,
               Prismatic.DecisionPipeline.ReasoningEngine,
               Prismatic.DecisionPipeline.UncertaintyEngine,
               Prismatic.DecisionPipeline.DecisionSynthesizer,
               Prismatic.DecisionPipeline.ExplanationEngine
             ]
    end
  end

  describe "run/2 — confidence propagation" do
    test "high-strength supporting signals produce :proceed band" do
      input = %{
        signals:
          for(
            cat <- [:legal, :financial, :integrity],
            do: %{category: cat, direction: :supports, strength: 0.95}
          ),
        hypotheses: [%{id: :h1, label: "proceed", prior: 0.7}]
      }

      assert {:ok, %Decision{decision: verdict, confidence: c}} =
               DecisionPipeline.run(input)

      assert verdict in [:proceed, :proceed_with_conditions]
      assert c >= 0.5
    end

    test "all-refuting signals produce :halt or :caution" do
      input = %{
        signals: [
          %{category: :legal, direction: :refutes, strength: 0.9},
          %{category: :financial, direction: :refutes, strength: 0.9}
        ],
        hypotheses: [%{id: :h1, label: "proceed", prior: 0.3}]
      }

      assert {:ok, %Decision{decision: verdict}} = DecisionPipeline.run(input)
      assert verdict in [:caution, :halt]
    end
  end
end
