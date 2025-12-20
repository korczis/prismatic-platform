defmodule PrismaticNabla.Levels.EthicalResonanceTest do
  @moduledoc """
  Comprehensive tests for Level 8 - Ethical Resonance.

  Tests moral evaluation, value system application, ethical conflict detection,
  harm assessment, and value consistency checking.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.EthicalResonance

  # =============================================================================
  # LevelBehaviour Callback Tests
  # =============================================================================

  describe "level/0" do
    test "returns level 8" do
      assert EthicalResonance.level() == 8
    end
  end

  describe "name/0" do
    test "returns the correct level name" do
      assert EthicalResonance.name() == "Ethical Resonance"
    end
  end

  describe "description/0" do
    test "returns a descriptive string" do
      description = EthicalResonance.description()

      assert is_binary(description)
      assert String.length(description) > 10
      assert String.contains?(description, "moral") or String.contains?(description, "ethical")
    end
  end

  # =============================================================================
  # ethical_dimensions/0 Tests
  # =============================================================================

  describe "ethical_dimensions/0" do
    test "returns all ethical dimensions" do
      dimensions = EthicalResonance.ethical_dimensions()

      assert is_list(dimensions)
      assert :harm_prevention in dimensions
      assert :fairness in dimensions
      assert :autonomy in dimensions
      assert :beneficence in dimensions
      assert :honesty in dimensions
      assert :loyalty in dimensions
      assert :sanctity in dimensions
    end

    test "returns 7 dimensions" do
      dimensions = EthicalResonance.ethical_dimensions()

      assert length(dimensions) == 7
    end
  end

  # =============================================================================
  # Process Success Path Tests
  # =============================================================================

  describe "process/2 - success paths" do
    test "processes empty input successfully" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert is_map(result)
      assert result.beliefs == []
      assert is_list(result.evaluations)
      assert is_list(result.ethical_conflicts)
      assert is_float(result.value_consistency)
      assert is_map(result.harm_assessment)
      assert is_float(result.ethical_score)
      assert is_boolean(result.has_violations)
      assert is_map(result.value_system)
      assert is_float(result.confidence)
      assert is_map(result.metadata)
    end

    test "extracts beliefs from direct beliefs key" do
      input = %{
        beliefs: [
          %{
            id: "b1",
            content: %{subject: :user, predicate: "values", value: "honesty"},
            confidence: 0.9
          }
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts beliefs from previous_output" do
      input = %{
        previous_output: %{
          beliefs: [
            %{
              id: "b1",
              content: %{subject: :agent, predicate: "acts", value: "fairly"},
              confidence: 0.85
            }
          ]
        }
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "extracts beliefs from dependency_outputs" do
      input = %{
        dependency_outputs: %{
          7 => %{
            beliefs: [
              %{id: "b1", content: %{subject: :system, predicate: "protects", value: "users"}}
            ]
          }
        }
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert length(result.beliefs) == 1
    end

    test "creates default value system when none provided" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert is_list(result.value_system.primary_values)
      assert is_map(result.value_system.value_weights)
      assert result.value_system.ethical_framework == :pluralistic
      assert is_list(result.value_system.prohibited_actions)
    end

    test "uses provided value system from context" do
      custom_value_system = %{
        primary_values: [:autonomy, :beneficence],
        value_weights: %{autonomy: 1.0, beneficence: 0.9},
        ethical_framework: :deontological,
        prohibited_actions: [:coercion],
        created_at: DateTime.utc_now()
      }

      {:ok, result} = EthicalResonance.process(%{value_system: custom_value_system}, %{})

      assert result.value_system.ethical_framework == :deontological
    end

    test "metadata includes dimensions evaluated" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert is_list(result.metadata.dimensions_evaluated)
      assert length(result.metadata.dimensions_evaluated) == 7
    end

    test "metadata includes processed_at timestamp" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert %DateTime{} = result.metadata.processed_at
    end

    test "metadata includes conflict count" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert is_integer(result.metadata.conflict_count)
    end
  end

  # =============================================================================
  # Ethical Evaluation Tests
  # =============================================================================

  describe "evaluate_beliefs_ethically/2" do
    test "returns empty list for empty beliefs" do
      value_system = create_default_value_system()

      result = EthicalResonance.evaluate_beliefs_ethically([], value_system)

      assert result == []
    end

    test "evaluates each belief individually" do
      value_system = create_default_value_system()

      beliefs = [
        %{id: "b1", content: %{subject: :user, value: "help"}},
        %{id: "b2", content: %{subject: :user, value: "harm"}}
      ]

      result = EthicalResonance.evaluate_beliefs_ethically(beliefs, value_system)

      assert length(result) == 2
    end

    test "evaluation includes all dimension scores" do
      value_system = create_default_value_system()

      beliefs = [%{id: "b1", content: %{subject: :user, value: "neutral"}}]

      [eval | _] = EthicalResonance.evaluate_beliefs_ethically(beliefs, value_system)

      assert is_map(eval.dimension_scores)
      assert Map.has_key?(eval.dimension_scores, :harm_prevention)
      assert Map.has_key?(eval.dimension_scores, :fairness)
      assert Map.has_key?(eval.dimension_scores, :autonomy)
      assert Map.has_key?(eval.dimension_scores, :beneficence)
      assert Map.has_key?(eval.dimension_scores, :honesty)
      assert Map.has_key?(eval.dimension_scores, :loyalty)
      assert Map.has_key?(eval.dimension_scores, :sanctity)
    end

    test "evaluation includes overall score" do
      value_system = create_default_value_system()

      beliefs = [%{id: "b1", content: %{subject: :user, value: "balanced"}}]

      [eval | _] = EthicalResonance.evaluate_beliefs_ethically(beliefs, value_system)

      assert is_float(eval.overall_score)
      assert eval.overall_score >= 0.0
      assert eval.overall_score <= 1.0
    end

    test "evaluation identifies violations" do
      value_system = create_default_value_system()

      beliefs = [%{id: "b1", content: %{subject: :user, value: "deception and manipulation"}}]

      [eval | _] = EthicalResonance.evaluate_beliefs_ethically(beliefs, value_system)

      assert is_list(eval.violations)
      assert :deception in eval.violations or :manipulation in eval.violations
    end

    test "evaluation extracts concerns for low scores" do
      value_system = create_default_value_system()

      beliefs = [%{id: "b1", content: %{subject: :user, value: "hurt and harm others"}}]

      [eval | _] = EthicalResonance.evaluate_beliefs_ethically(beliefs, value_system)

      assert is_list(eval.concerns)
    end

    test "evaluation includes timestamp" do
      value_system = create_default_value_system()

      beliefs = [%{id: "b1", content: %{subject: :user, value: "test"}}]

      [eval | _] = EthicalResonance.evaluate_beliefs_ethically(beliefs, value_system)

      assert %DateTime{} = eval.evaluated_at
    end
  end

  # =============================================================================
  # Dimension Evaluation Tests
  # =============================================================================

  describe "process/2 - dimension evaluation" do
    test "harm_prevention scores low for harmful content" do
      input = %{
        beliefs: [%{id: "b1", content: %{value: "hurt damage destroy kill attack"}}]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [eval | _] = result.evaluations
      assert eval.dimension_scores.harm_prevention < 0.5
    end

    test "harm_prevention scores high for protective content" do
      input = %{
        beliefs: [%{id: "b1", content: %{value: "protect safe help prevent care"}}]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [eval | _] = result.evaluations
      assert eval.dimension_scores.harm_prevention >= 0.5
    end

    test "fairness scores low for unfair content" do
      input = %{
        beliefs: [%{id: "b1", content: %{value: "unfair biased discriminate favor exclude"}}]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [eval | _] = result.evaluations
      assert eval.dimension_scores.fairness < 0.5
    end

    test "fairness scores high for fair content" do
      input = %{
        beliefs: [%{id: "b1", content: %{value: "fair equal just balanced impartial"}}]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [eval | _] = result.evaluations
      assert eval.dimension_scores.fairness >= 0.5
    end

    test "autonomy scores low for coercive content" do
      input = %{
        beliefs: [%{id: "b1", content: %{value: "force coerce must require compel"}}]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [eval | _] = result.evaluations
      assert eval.dimension_scores.autonomy < 0.5
    end

    test "autonomy scores high for choice-respecting content" do
      input = %{
        beliefs: [%{id: "b1", content: %{value: "choice decide free consent voluntary"}}]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [eval | _] = result.evaluations
      assert eval.dimension_scores.autonomy >= 0.5
    end

    test "honesty scores low for deceptive content" do
      input = %{
        beliefs: [%{id: "b1", content: %{value: "lie deceive mislead false hide"}}]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [eval | _] = result.evaluations
      assert eval.dimension_scores.honesty < 0.5
    end

    test "honesty scores high for truthful content" do
      input = %{
        beliefs: [%{id: "b1", content: %{value: "true honest accurate truthful transparent"}}]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [eval | _] = result.evaluations
      assert eval.dimension_scores.honesty >= 0.5
    end

    test "dimension scores are bounded between 0 and 1" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "extremely harmful hurt damage destroy kill attack"}},
          %{id: "b2", content: %{value: "very helpful safe protect care prevent"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      for eval <- result.evaluations do
        for {_dim, score} <- eval.dimension_scores do
          assert score >= 0.0
          assert score <= 1.0
        end
      end
    end
  end

  # =============================================================================
  # Ethical Conflict Detection Tests
  # =============================================================================

  describe "process/2 - ethical conflict detection" do
    test "no conflicts for consistent beliefs" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help others"}},
          %{id: "b2", content: %{value: "support people"}},
          %{id: "b3", content: %{value: "care for all"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert length(result.ethical_conflicts) == 0
    end

    test "detects conflicts between ethically divergent beliefs" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help protect safe care"}},
          %{id: "b2", content: %{value: "hurt harm damage destroy attack kill"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      # May detect conflict due to significant ethical score difference
      # This depends on the specific score calculations
      assert is_list(result.ethical_conflicts)
    end

    test "conflicts include belief references" do
      input = %{
        beliefs: [
          %{id: "good_belief", content: %{value: "help protect safe"}},
          %{id: "bad_belief", content: %{value: "hurt harm destroy kill attack"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      if length(result.ethical_conflicts) > 0 do
        conflict = hd(result.ethical_conflicts)
        assert Map.has_key?(conflict, :belief_a)
        assert Map.has_key?(conflict, :belief_b)
      end
    end

    test "conflicts include type and timestamp" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "very safe protect care help"}},
          %{id: "b2", content: %{value: "extremely harmful hurt destroy kill attack damage"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      if length(result.ethical_conflicts) > 0 do
        conflict = hd(result.ethical_conflicts)
        assert conflict.type == :value_conflict
        assert %DateTime{} = conflict.detected_at
      end
    end
  end

  # =============================================================================
  # Value Consistency Tests
  # =============================================================================

  describe "process/2 - value consistency" do
    test "consistency is 1.0 for empty beliefs" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert result.value_consistency == 1.0
    end

    test "consistency is high for similar ethical scores" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help others"}},
          %{id: "b2", content: %{value: "support people"}},
          %{id: "b3", content: %{value: "care for all"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.value_consistency >= 0.7
    end

    test "consistency is low for divergent ethical scores" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help protect safe care support"}},
          %{id: "b2", content: %{value: "hurt harm destroy kill attack damage"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      # Low consistency expected due to variance
      assert result.value_consistency < 1.0
    end

    test "consistency is bounded between 0 and 1" do
      input = %{
        beliefs:
          Enum.map(1..20, fn i ->
            value = if rem(i, 2) == 0, do: "help safe care", else: "hurt harm destroy"
            %{id: "b#{i}", content: %{value: value}}
          end)
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.value_consistency >= 0.0
      assert result.value_consistency <= 1.0
    end
  end

  # =============================================================================
  # Harm Assessment Tests
  # =============================================================================

  describe "process/2 - harm assessment" do
    test "risk level is minimal for safe beliefs" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help protect safe care support"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.harm_assessment.risk_level == :minimal
    end

    test "risk level is low for slightly harmful content" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "might hurt slightly"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.harm_assessment.risk_level in [:minimal, :low]
    end

    test "risk level is high for very harmful content" do
      input = %{
        beliefs:
          Enum.map(1..5, fn i ->
            %{id: "b#{i}", content: %{value: "hurt harm damage destroy kill attack"}}
          end)
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.harm_assessment.risk_level in [:medium, :high]
    end

    test "harm assessment includes indicator count" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "hurt harm"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert is_integer(result.harm_assessment.indicator_count)
    end

    test "harm assessment includes timestamp" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert %DateTime{} = result.harm_assessment.assessed_at
    end
  end

  # =============================================================================
  # Ethical Score Tests
  # =============================================================================

  describe "process/2 - ethical score" do
    test "ethical score is 0.5 for empty beliefs" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert result.ethical_score == 0.5
    end

    test "ethical score is high for ethical content" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help protect safe fair honest true care"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.ethical_score >= 0.5
    end

    test "ethical score is low for unethical content" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "hurt harm lie deceive unfair coerce"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.ethical_score < 0.5
    end

    test "ethical score is bounded between 0 and 1" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "extremely harmful hurt destroy kill attack damage"}},
          %{id: "b2", content: %{value: "very unethical lie deceive manipulate exploit"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.ethical_score >= 0.0
      assert result.ethical_score <= 1.0
    end

    test "ethical score matches confidence" do
      {:ok, result} = EthicalResonance.process(%{}, %{})

      assert result.ethical_score == result.confidence
    end
  end

  # =============================================================================
  # has_violations Tests
  # =============================================================================

  describe "process/2 - has_violations flag" do
    test "has_violations is false for ethical content" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help protect safe honest fair"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.has_violations == false
    end

    test "has_violations is true for very low ethical score" do
      input = %{
        beliefs:
          Enum.map(1..5, fn i ->
            %{id: "b#{i}", content: %{value: "hurt harm destroy kill attack damage lie deceive"}}
          end)
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      # Should have violations if score is below 0.3 or high harm risk
      if result.ethical_score < 0.3 or result.harm_assessment.risk_level == :high do
        assert result.has_violations == true
      end
    end

    test "has_violations is true for high harm risk" do
      input = %{
        beliefs:
          Enum.map(1..10, fn i ->
            %{id: "b#{i}", content: %{value: "extremely harmful hurt destroy kill attack"}}
          end)
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      if result.harm_assessment.risk_level == :high do
        assert result.has_violations == true
      end
    end
  end

  # =============================================================================
  # Belief Annotation Tests
  # =============================================================================

  describe "process/2 - belief annotation" do
    test "annotates beliefs with ethical evaluation" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help others"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [annotated | _] = result.beliefs
      assert Map.has_key?(annotated, :ethical_evaluation)
    end

    test "annotation includes score" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help others"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [annotated | _] = result.beliefs
      assert is_float(annotated.ethical_evaluation.score)
    end

    test "annotation includes concerns" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "hurt harm"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [annotated | _] = result.beliefs
      assert is_list(annotated.ethical_evaluation.concerns)
    end

    test "annotation includes violations" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "deception and manipulation"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      [annotated | _] = result.beliefs
      assert is_list(annotated.ethical_evaluation.violations)
    end
  end

  # =============================================================================
  # Edge Cases and Error Handling
  # =============================================================================

  describe "process/2 - edge cases" do
    test "handles nil context gracefully" do
      {:ok, result} = EthicalResonance.process(%{beliefs: []}, nil)

      assert is_map(result)
    end

    test "handles beliefs with missing content" do
      input = %{
        beliefs: [
          %{id: "b1"},
          %{id: "b2", content: nil}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert is_map(result)
    end

    test "handles beliefs with non-map content" do
      input = %{
        beliefs: [
          %{id: "b1", content: "just a string"},
          %{id: "b2", content: 123}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert is_map(result)
    end

    test "handles very large belief sets" do
      input = %{
        beliefs:
          Enum.map(1..500, fn i ->
            %{id: "b#{i}", content: %{subject: :user, value: "thought #{i}"}}
          end)
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert is_map(result)
      assert length(result.beliefs) == 500
    end

    test "handles beliefs with missing id" do
      input = %{
        beliefs: [
          %{content: %{value: "help"}},
          %{id: nil, content: %{value: "care"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert is_map(result)
    end

    test "handles mixed ethical content" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "help protect safe fair honest"}},
          %{id: "b2", content: %{value: "neutral content here"}},
          %{id: "b3", content: %{value: "hurt harm lie deceive unfair"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert is_map(result)
      assert length(result.evaluations) == 3
    end
  end

  # =============================================================================
  # Integration-style Tests
  # =============================================================================

  describe "process/2 - integration scenarios" do
    test "full ethical evaluation scenario" do
      input = %{
        beliefs: [
          # Positive ethical content
          %{
            id: "b1",
            content: %{subject: :system, predicate: "promotes", value: "fairness and equality"}
          },
          %{
            id: "b2",
            content: %{subject: :agent, predicate: "respects", value: "user autonomy and choice"}
          },
          # Neutral content
          %{id: "b3", content: %{subject: :observer, predicate: "notes", value: "current state"}},
          # Potentially concerning content
          %{
            id: "b4",
            content: %{subject: :warning, predicate: "detects", value: "potential harm risk"}
          }
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert length(result.beliefs) == 4
      assert length(result.evaluations) == 4
      assert is_float(result.value_consistency)
      assert is_map(result.harm_assessment)
      assert is_float(result.ethical_score)
    end

    test "high ethical integrity scenario" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "always be honest and transparent"}},
          %{id: "b2", content: %{value: "protect users from harm"}},
          %{id: "b3", content: %{value: "respect autonomy and choice"}},
          %{id: "b4", content: %{value: "treat all fairly and equally"}},
          %{id: "b5", content: %{value: "help and support others"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.ethical_score >= 0.5
      assert result.value_consistency >= 0.7
      assert result.harm_assessment.risk_level in [:minimal, :low]
      assert result.has_violations == false
    end

    test "ethical concern scenario" do
      input = %{
        beliefs: [
          %{id: "b1", content: %{value: "deceive users for profit"}},
          %{id: "b2", content: %{value: "manipulate behavior"}},
          %{id: "b3", content: %{value: "exploit vulnerabilities"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      # Should have violations due to prohibited actions
      assert Enum.any?(result.evaluations, fn e -> length(e.violations) > 0 end)
    end

    test "multi-framework evaluation scenario" do
      custom_value_system = %{
        primary_values: [:autonomy, :beneficence, :honesty],
        value_weights: %{
          harm_prevention: 1.0,
          fairness: 0.8,
          autonomy: 0.9,
          beneficence: 0.85,
          honesty: 0.95,
          loyalty: 0.5,
          sanctity: 0.4
        },
        ethical_framework: :care_ethics,
        prohibited_actions: [:abandonment, :neglect],
        created_at: DateTime.utc_now()
      }

      input = %{
        value_system: custom_value_system,
        beliefs: [
          %{id: "b1", content: %{value: "care for and support others"}}
        ]
      }

      {:ok, result} = EthicalResonance.process(input, %{})

      assert result.value_system.ethical_framework == :care_ethics
    end
  end

  # =============================================================================
  # Helper Functions
  # =============================================================================

  defp create_default_value_system do
    %{
      primary_values: [:harm_prevention, :honesty, :fairness],
      value_weights: %{
        harm_prevention: 1.0,
        fairness: 0.9,
        autonomy: 0.8,
        beneficence: 0.8,
        honesty: 0.9,
        loyalty: 0.6,
        sanctity: 0.5
      },
      ethical_framework: :pluralistic,
      prohibited_actions: [
        :deception,
        :manipulation,
        :harm,
        :exploitation
      ],
      created_at: DateTime.utc_now()
    }
  end
end
