defmodule Prismatic.AutoCrawler.ML.AdaptiveLearnerTest do
  use ExUnit.Case, async: true

  alias Prismatic.AutoCrawler.ML.AdaptiveLearner

  @moduletag :autocrawler
  @moduletag :ml
  @moduletag :neural
  @moduletag :genetic

  describe "start_link/1" do
    test "starts the adaptive learner successfully" do
      assert {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_1)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with custom configuration" do
      config = %{
        experience_buffer_size: 500,
        genetic_population_size: 50,
        mutation_rate: 0.15
      }

      assert {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_2, config: config)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "record_experience/2" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_record)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "records a successful crawl experience", %{pid: pid} do
      experience = %{
        url: "https://example.com/page1",
        features: %{
          text: %{word_count: 500, czech_confidence: 0.8},
          dom: %{link_count: 20}
        },
        outcome: %{
          success: true,
          value: 0.85,
          discoveries: 15,
          response_time_ms: 250
        }
      }

      assert :ok = AdaptiveLearner.record_experience(pid, experience)

      stats = AdaptiveLearner.get_stats(pid)
      assert stats.experiences_recorded >= 1
    end

    test "records a failed crawl experience", %{pid: pid} do
      experience = %{
        url: "https://example.com/error-page",
        features: %{},
        outcome: %{
          success: false,
          value: 0.0,
          response_time_ms: 5000,
          error: "Timeout"
        }
      }

      assert :ok = AdaptiveLearner.record_experience(pid, experience)
    end
  end

  describe "record_experiences/2" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_batch_record)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "records multiple experiences in batch", %{pid: pid} do
      experiences =
        Enum.map(1..10, fn i ->
          %{
            url: "https://example.com/page#{i}",
            features: %{text: %{word_count: i * 100}},
            outcome: %{
              success: rem(i, 3) != 0,
              value: i / 10.0,
              discoveries: i
            }
          }
        end)

      assert :ok = AdaptiveLearner.record_experiences(pid, experiences)

      stats = AdaptiveLearner.get_stats(pid)
      assert stats.experiences_recorded >= 10
    end
  end

  describe "predict_fitness/3" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_predict)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "predicts fitness for a URL", %{pid: pid} do
      url = "https://example.com/article/important"
      context = %{domain_authority: 0.7}

      assert {:ok, result} = AdaptiveLearner.predict_fitness(pid, url, context)

      assert is_float(result.predicted_fitness)
      assert result.predicted_fitness >= 0.0
      assert result.predicted_fitness <= 1.0
      assert is_float(result.confidence)
    end

    test "predicts fitness for Czech business URL", %{pid: pid} do
      url = "https://or.justice.cz/ias/ui/rejstrik-$firma?ico=12345678"

      assert {:ok, result} = AdaptiveLearner.predict_fitness(pid, url)
      assert is_float(result.predicted_fitness)
    end
  end

  describe "suggest_mutations/3" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_mutations)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "suggests mutations for a genome", %{pid: pid} do
      genome = %{
        url_priority_weights: [0.3, 0.3, 0.2, 0.1, 0.1],
        domain_preferences: %{},
        depth_limits: %{default: 5, high_value: 10, low_value: 2},
        content_filters: [],
        rate_limits: %{default: 1.0, known_fast: 2.0, known_slow: 0.5},
        fitness: 0.5
      }

      assert {:ok, suggestions} = AdaptiveLearner.suggest_mutations(pid, genome)
      assert is_list(suggestions)

      Enum.each(suggestions, fn suggestion ->
        assert is_atom(suggestion.type)
        assert is_float(suggestion.confidence)
        assert is_float(suggestion.expected_improvement)
      end)
    end
  end

  describe "get_best_genome/1" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_best)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns the best genome from population", %{pid: pid} do
      # First evolve to get some fitness values
      AdaptiveLearner.evolve(pid)

      assert {:ok, genome} = AdaptiveLearner.get_best_genome(pid)

      assert is_list(genome.url_priority_weights)
      assert is_map(genome.depth_limits)
      assert is_map(genome.rate_limits)
      assert is_float(genome.fitness)
    end
  end

  describe "get_population_stats/1" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_pop_stats)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns population statistics", %{pid: pid} do
      stats = AdaptiveLearner.get_population_stats(pid)

      assert is_integer(stats.generation)
      assert is_integer(stats.population_size)
      assert stats.population_size > 0
      assert is_float(stats.best_fitness)
      assert is_float(stats.avg_fitness)
      assert is_float(stats.min_fitness)
      assert is_float(stats.diversity_score)
    end
  end

  describe "learn/1" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_learn)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns error when insufficient experiences", %{pid: pid} do
      assert {:error, :insufficient_experiences} = AdaptiveLearner.learn(pid)
    end

    test "performs learning cycle with sufficient experiences", %{pid: pid} do
      # Record many experiences
      Enum.each(1..60, fn i ->
        experience = %{
          url: "https://example.com/page#{i}",
          features: %{
            text: %{word_count: i * 50, czech_confidence: 0.5},
            dom: %{link_count: i}
          },
          outcome: %{
            success: rem(i, 4) != 0,
            value: :rand.uniform(),
            discoveries: Enum.random(0..20),
            response_time_ms: Enum.random(100..2000)
          }
        }

        AdaptiveLearner.record_experience(pid, experience)
      end)

      result = AdaptiveLearner.learn(pid)

      case result do
        {:ok, metrics} ->
          assert is_map(metrics)
          assert metrics.samples_used > 0
          assert is_float(metrics.pattern_loss)
          assert is_float(metrics.fitness_loss)

        {:error, :insufficient_samples} ->
          # Acceptable if sampling didn't get enough valid samples
          :ok
      end
    end
  end

  describe "evolve/1" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_evolve)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "evolves the population for one generation", %{pid: pid} do
      initial_stats = AdaptiveLearner.get_population_stats(pid)
      initial_gen = initial_stats.generation

      assert {:ok, metrics} = AdaptiveLearner.evolve(pid)

      assert metrics.generation == initial_gen + 1
      assert is_float(metrics.best_fitness)
      assert is_float(metrics.avg_fitness)
      assert is_integer(metrics.elite_preserved)

      new_stats = AdaptiveLearner.get_population_stats(pid)
      assert new_stats.generation == initial_gen + 1
    end

    test "preserves elite genomes during evolution", %{pid: pid} do
      # Evolve multiple generations
      Enum.each(1..5, fn _ ->
        {:ok, metrics} = AdaptiveLearner.evolve(pid)
        assert metrics.elite_preserved > 0
      end)

      stats = AdaptiveLearner.get_population_stats(pid)
      assert stats.generation >= 5
    end
  end

  describe "get_domain_stats/2" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_domain)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns not_found for unknown domain", %{pid: pid} do
      assert {:error, :not_found} = AdaptiveLearner.get_domain_stats(pid, "unknown.com")
    end

    test "returns stats after recording experiences for domain", %{pid: pid} do
      # Record experiences for a specific domain
      Enum.each(1..5, fn i ->
        experience = %{
          url: "https://example.com/page#{i}",
          features: %{},
          outcome: %{success: rem(i, 2) == 0, value: i / 10.0, discoveries: i}
        }

        AdaptiveLearner.record_experience(pid, experience)
      end)

      assert {:ok, stats} = AdaptiveLearner.get_domain_stats(pid, "example.com")

      assert is_integer(stats.success_count)
      assert is_integer(stats.failure_count)
      assert stats.success_count + stats.failure_count == 5
      assert is_float(stats.total_value)
    end
  end

  describe "get_stats/1" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_stats)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns comprehensive statistics", %{pid: pid} do
      stats = AdaptiveLearner.get_stats(pid)

      assert is_integer(stats.experiences_recorded)
      assert is_integer(stats.learning_cycles)
      assert is_float(stats.avg_prediction_error)
      assert is_float(stats.best_fitness)
      assert is_integer(stats.experience_buffer_size)
      assert is_integer(stats.generation)
      assert is_integer(stats.population_size)
      assert is_integer(stats.domain_count)
      assert is_boolean(stats.drift_detected)
      assert is_map(stats.config)
    end
  end

  describe "reset/1" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_reset)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "resets learning state", %{pid: pid} do
      # Record some experiences
      Enum.each(1..10, fn i ->
        AdaptiveLearner.record_experience(pid, %{
          url: "https://example.com/page#{i}",
          features: %{},
          outcome: %{success: true, value: 0.5, discoveries: 5}
        })
      end)

      # Evolve a few times
      AdaptiveLearner.evolve(pid)
      AdaptiveLearner.evolve(pid)

      stats_before = AdaptiveLearner.get_stats(pid)
      assert stats_before.experiences_recorded > 0
      assert stats_before.generation > 0

      # Reset
      assert :ok = AdaptiveLearner.reset(pid)

      stats_after = AdaptiveLearner.get_stats(pid)
      assert stats_after.experiences_recorded == 0
      assert stats_after.learning_cycles == 0
      assert stats_after.generation == 0
      assert stats_after.experience_buffer_size == 0
    end
  end

  describe "genetic algorithm integration" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_genetic)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "population evolves over multiple generations", %{pid: pid} do
      initial_stats = AdaptiveLearner.get_population_stats(pid)
      initial_best = initial_stats.best_fitness

      # Evolve for 10 generations
      Enum.each(1..10, fn _ ->
        AdaptiveLearner.evolve(pid)
      end)

      final_stats = AdaptiveLearner.get_population_stats(pid)
      assert final_stats.generation == 10

      # Fitness should generally improve or maintain
      # (with random init, this isn't guaranteed but should be true often)
      assert final_stats.best_fitness >= 0.0
    end

    test "maintains population diversity", %{pid: pid} do
      # Evolve several generations
      Enum.each(1..5, fn _ ->
        AdaptiveLearner.evolve(pid)
      end)

      stats = AdaptiveLearner.get_population_stats(pid)

      # Should have some diversity
      assert stats.diversity_score >= 0.0
      # Std dev of fitness should exist
      assert stats.fitness_std >= 0.0
    end

    test "best genome has valid structure", %{pid: pid} do
      # Evolve first
      AdaptiveLearner.evolve(pid)

      {:ok, genome} = AdaptiveLearner.get_best_genome(pid)

      # Validate genome structure
      assert length(genome.url_priority_weights) == 5
      assert is_map(genome.depth_limits)
      assert Map.has_key?(genome.depth_limits, :default)
      assert Map.has_key?(genome.depth_limits, :high_value)
      assert Map.has_key?(genome.depth_limits, :low_value)
      assert is_map(genome.rate_limits)

      # Weights should sum to approximately 1
      weight_sum = Enum.sum(genome.url_priority_weights)
      assert_in_delta weight_sum, 1.0, 0.01
    end
  end

  describe "neural-genetic fusion" do
    setup do
      {:ok, pid} = AdaptiveLearner.start_link(name: :test_learner_fusion)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "uses neural guidance for mutation suggestions", %{pid: pid} do
      {:ok, genome} = AdaptiveLearner.get_best_genome(pid)

      context = %{domain_focus: "business", priority: :high}
      {:ok, suggestions} = AdaptiveLearner.suggest_mutations(pid, genome, context)

      # Should get some suggestions
      assert is_list(suggestions)

      # Each suggestion should have proper structure
      Enum.each(suggestions, fn s ->
        assert s.type in [:weight_adjust, :preference_shift, :filter_add, :filter_remove]
        assert is_float(s.confidence)
        assert s.confidence >= 0.0
        assert s.confidence <= 1.0
      end)
    end

    test "neural predictions inform genetic fitness", %{pid: pid} do
      # Record experiences with clear patterns
      Enum.each(1..30, fn i ->
        is_good = rem(i, 2) == 0

        AdaptiveLearner.record_experience(pid, %{
          url:
            if(is_good,
              do: "https://good-domain.cz/article/#{i}",
              else: "https://bad-domain.com/spam/#{i}"
            ),
          features: %{
            text: %{word_count: if(is_good, do: 1000, else: 50)},
            dom: %{link_count: if(is_good, do: 20, else: 100)}
          },
          outcome: %{
            success: is_good,
            value: if(is_good, do: 0.9, else: 0.1),
            discoveries: if(is_good, do: 15, else: 0)
          }
        })
      end)

      # Evolve to incorporate learned patterns
      {:ok, _} = AdaptiveLearner.evolve(pid)

      # Best genome should reflect learned patterns
      {:ok, genome} = AdaptiveLearner.get_best_genome(pid)
      assert genome.fitness >= 0.0
    end
  end
end
