defmodule Prismatic.DecisionPipeline.Reasoners.NablaTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline
  alias Prismatic.DecisionPipeline.Reasoners.Nabla

  describe "from_nabla_output/1" do
    test "nil returns empty reasoning with :nabla method" do
      assert Nabla.from_nabla_output(nil) == %{
               hypotheses: [],
               top_hypothesis: nil,
               contradiction_index: 0.0,
               method: :nabla
             }
    end

    test "empty map returns empty hypotheses" do
      result = Nabla.from_nabla_output(%{})
      assert result.method == :nabla
      assert result.hypotheses == []
      assert result.top_hypothesis == nil
      assert result.contradiction_index == 0.0
    end

    test "entity_estimate produces single hypothesis" do
      output = %{
        entity_estimate: %{
          classification: :existence,
          subject: "user_123",
          confidence_range: {0.7, 0.9},
          confidence_level: :high
        }
      }

      result = Nabla.from_nabla_output(output)

      assert result.method == :nabla
      assert [hypothesis] = result.hypotheses
      assert hypothesis.id == "user_123"
      assert hypothesis.label == "existence"
      assert_in_delta hypothesis.score, 0.8, 0.001
      assert result.top_hypothesis == hypothesis
    end

    test "uses confidence_level when range absent" do
      output = %{entity_estimate: %{classification: :estimate, confidence_level: :medium}}

      result = Nabla.from_nabla_output(output)
      [hypothesis] = result.hypotheses
      assert hypothesis.score == 0.55
    end

    test "uses scalar :confidence when present" do
      output = %{entity_estimate: %{classification: :estimate, confidence: 0.42}}
      [hypothesis] = Nabla.from_nabla_output(output).hypotheses
      assert hypothesis.score == 0.42
    end

    test "atom subject is used as id verbatim" do
      output = %{entity_estimate: %{classification: :existence, subject: :alice, confidence_level: :low}}
      [hypothesis] = Nabla.from_nabla_output(output).hypotheses
      assert hypothesis.id == :alice
    end

    test "missing subject falls back to classification atom" do
      output = %{entity_estimate: %{classification: :hypothesis_x, confidence_level: :high}}
      [hypothesis] = Nabla.from_nabla_output(output).hypotheses
      assert hypothesis.id == :hypothesis_x
    end

    test "missing classification falls back to :nabla_estimate id" do
      output = %{entity_estimate: %{confidence_level: :medium}}
      [hypothesis] = Nabla.from_nabla_output(output).hypotheses
      assert hypothesis.id == :nabla_estimate
    end

    test "supporting count = sum of signal counts across clusters" do
      output = %{
        entity_estimate: %{classification: :x, confidence_level: :high},
        signal_clusters: [
          %{modality: :textual, count: 5, signals: []},
          %{modality: :structural, count: 3, signals: []}
        ]
      }

      [hypothesis] = Nabla.from_nabla_output(output).hypotheses
      assert hypothesis.supporting == 8
    end

    test "falls back to length(signals) when count missing" do
      output = %{
        entity_estimate: %{classification: :x, confidence_level: :high},
        signal_clusters: [
          %{modality: :textual, signals: [%{}, %{}, %{}]},
          %{modality: :structural, signals: [%{}]}
        ]
      }

      [hypothesis] = Nabla.from_nabla_output(output).hypotheses
      assert hypothesis.supporting == 4
    end

    test "refuting count = number of contradictions" do
      output = %{
        entity_estimate: %{classification: :x, confidence_level: :high},
        contradictions: [%{severity: 0.5}, %{severity: 0.8}]
      }

      [hypothesis] = Nabla.from_nabla_output(output).hypotheses
      assert hypothesis.refuting == 2
    end

    test "contradiction_index averages severities" do
      output = %{
        entity_estimate: %{classification: :x, confidence_level: :medium},
        contradictions: [%{severity: 0.4}, %{severity: 0.8}]
      }

      result = Nabla.from_nabla_output(output)
      assert_in_delta result.contradiction_index, 0.6, 0.001
    end

    test "contradiction_index = 0.0 for no contradictions" do
      output = %{entity_estimate: %{classification: :x, confidence_level: :medium}}
      result = Nabla.from_nabla_output(output)
      assert result.contradiction_index == 0.0
    end

    test "contradiction_index clamps to [0,1]" do
      output = %{
        entity_estimate: %{classification: :x, confidence_level: :high},
        contradictions: [%{severity: 1.5}, %{severity: -0.2}]
      }

      result = Nabla.from_nabla_output(output)
      assert result.contradiction_index >= 0.0
      assert result.contradiction_index <= 1.0
    end
  end

  describe "reason/1" do
    test "extracts nabla_output from decision.normalized" do
      decision = %Decision{
        id: "test",
        input: %{},
        normalized: %{
          nabla_output: %{
            entity_estimate: %{classification: :stable, confidence_level: :high}
          }
        }
      }

      result = Nabla.reason(decision)
      assert result.method == :nabla
      assert [%{label: "stable"}] = result.hypotheses
    end

    test "missing nabla_output returns empty hypotheses" do
      decision = %Decision{id: "test", input: %{}, normalized: %{}}
      result = Nabla.reason(decision)
      assert result.hypotheses == []
    end
  end

  describe "end-to-end pipeline with reasoning_method: :nabla" do
    test "pipeline produces decision when nabla_output supplied" do
      input = %{
        domain: :generic,
        nabla_output: %{
          entity_estimate: %{
            classification: :existence,
            subject: "user_42",
            confidence_range: {0.8, 0.9},
            confidence_level: :high
          },
          signal_clusters: [%{modality: :textual, count: 4, signals: []}],
          contradictions: []
        }
      }

      assert {:ok, %Decision{} = decision} =
               DecisionPipeline.run(input, reasoning_method: :nabla)

      assert decision.reasoning.method == :nabla
      assert decision.reasoning.top_hypothesis.label == "existence"
      assert decision.confidence > 0.7
      assert decision.decision in [:proceed, :proceed_with_conditions]
    end

    test "pipeline with :nabla method but missing output produces insufficient_input" do
      assert {:ok, %Decision{decision: :insufficient_input}} =
               DecisionPipeline.run(%{}, reasoning_method: :nabla)
    end

    test "high contradictions reduce confidence" do
      input = %{
        domain: :generic,
        nabla_output: %{
          entity_estimate: %{classification: :existence, confidence_level: :medium},
          contradictions: [
            %{severity: 0.9},
            %{severity: 0.8},
            %{severity: 0.95}
          ]
        }
      }

      assert {:ok, %Decision{} = decision} =
               DecisionPipeline.run(input, reasoning_method: :nabla)

      assert decision.confidence < 0.55
    end

    test "telemetry metadata records :nabla method via stage span" do
      handler_id = "nabla-method-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision, :complete],
        fn _, _, _metadata, _ -> send(test_pid, :complete_fired) end,
        nil
      )

      input = %{
        nabla_output: %{
          entity_estimate: %{classification: :x, confidence_level: :high}
        }
      }

      try do
        assert {:ok, %Decision{reasoning: %{method: :nabla}}} =
                 DecisionPipeline.run(input, reasoning_method: :nabla)

        assert_received :complete_fired
      after
        :telemetry.detach(handler_id)
      end
    end
  end
end
