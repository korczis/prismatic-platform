defmodule Prismatic.Mycelium.FitnessEvaluatorTest do
  use ExUnit.Case, async: true
  alias Prismatic.Mycelium.FitnessEvaluator

  describe "evaluate_fitness/1" do
    test "evaluates high-quality OSINT pattern" do
      pattern = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        success_metrics: %{
          accuracy: 0.95,
          speed: 800,
          completeness: 0.90,
          efficiency: 0.88
        },
        context: %{
          investigation_type: :email_breach,
          data_sources: ["haveibeenpwned", "shodan", "virustotal"],
          confidence_threshold: 0.8
        }
      }

      assert {:ok, fitness_score} = FitnessEvaluator.evaluate_fitness(pattern)
      # Should be high fitness
      assert fitness_score >= 0.8
      assert fitness_score <= 1.0
    end

    test "evaluates detailed fitness breakdown" do
      pattern = %{
        domain: :catch,
        agent_id: "threat-detection-specialist",
        success_metrics: %{
          accuracy: 0.85,
          speed: 1500,
          completeness: 0.80,
          efficiency: 0.75
        },
        context: %{
          security_domain: :malware,
          threat_type: :trojan,
          detection_method: "ml_enhanced",
          severity_level: :high,
          indicators: ["file_hash", "network_signature", "behavioral_pattern"]
        }
      }

      assert {:ok, breakdown} = FitnessEvaluator.evaluate_with_breakdown(pattern)

      assert %{
               fitness_score: fitness_score,
               performance_score: performance_score,
               reliability_score: reliability_score,
               efficiency_score: efficiency_score,
               novelty_score: novelty_score,
               category: category,
               propagation_eligible: propagation_eligible,
               persistence_eligible: persistence_eligible
             } = breakdown

      # Verify score ranges
      assert fitness_score >= 0.0 and fitness_score <= 1.0
      assert performance_score >= 0.0 and performance_score <= 1.0
      assert reliability_score >= 0.0 and reliability_score <= 1.0
      assert efficiency_score >= 0.0 and efficiency_score <= 1.0
      assert novelty_score >= 0.0 and novelty_score <= 1.0

      # Verify category classification
      assert category in [:exceptional, :excellent, :good, :acceptable, :poor]

      # Verify eligibility flags
      assert is_boolean(propagation_eligible)
      assert is_boolean(persistence_eligible)

      # High-quality pattern should be eligible for propagation
      if fitness_score >= 0.7 do
        assert propagation_eligible
      end

      if fitness_score >= 0.8 do
        assert persistence_eligible
      end
    end

    test "handles low-quality patterns" do
      pattern = %{
        domain: :societies,
        agent_id: "basic-coordinator",
        success_metrics: %{
          accuracy: 0.3,
          speed: 5000,
          completeness: 0.2,
          efficiency: 0.1
        },
        context: %{
          coordination_type: :basic,
          agent_count: 2
        }
      }

      assert {:ok, fitness_score} = FitnessEvaluator.evaluate_fitness(pattern)
      # Should be low fitness
      assert fitness_score < 0.7
      assert fitness_score >= 0.0

      assert {:ok, breakdown} = FitnessEvaluator.evaluate_with_breakdown(pattern)
      assert breakdown.category in [:acceptable, :poor]
      refute breakdown.propagation_eligible
      refute breakdown.persistence_eligible
    end

    test "evaluates different domain patterns" do
      domains = [
        {:osint, %{investigation_type: :ip_analysis, data_sources: ["shodan"]}},
        {:nabla, %{algorithm: "newton_method", convergence_criteria: %{tolerance: 0.001}}},
        {:catch, %{detection_method: "signature_based", severity_level: :medium}},
        {:societies, %{consensus_mechanism: :byzantine, agent_count: 10}}
      ]

      for {domain, context} <- domains do
        pattern = %{
          domain: domain,
          agent_id: "#{domain}-specialist",
          success_metrics: %{accuracy: 0.8, speed: 1000, completeness: 0.75, efficiency: 0.7},
          context: context
        }

        assert {:ok, fitness_score} = FitnessEvaluator.evaluate_fitness(pattern)
        assert fitness_score >= 0.0 and fitness_score <= 1.0
      end
    end

    test "handles missing success metrics gracefully" do
      pattern = %{
        domain: :osint,
        agent_id: "test-agent",
        context: %{}
      }

      assert {:error, :missing_success_metrics} = FitnessEvaluator.evaluate_fitness(pattern)
    end
  end
end
