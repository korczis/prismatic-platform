defmodule Mix.Tasks.Genetics do
  @moduledoc """
  Genetic Evolution Management for Post-COSMIC Platform Advancement.

  This task enables genetic evolution capabilities beyond traditional quality domains,
  allowing the platform to evolve and optimize itself using genetic algorithms.

  ## Commands

    mix genetics.status           # Show genetic evolution system status
    mix genetics.start            # Start genetic evolution processes
    mix genetics.evolve           # Run one evolution cycle
    mix genetics.simulate         # Run evolution simulation
    mix genetics.population       # Show current population status
    mix genetics.best             # Show best performing individuals

  """
  use Mix.Task

  alias Prismatic.Genetics.Commander

  @shortdoc "Manage genetic evolution system for post-COSMIC advancement"

  @impl Mix.Task
  def run(["status"]) do
    Mix.shell().info("🧬 Genetic Evolution System Status")
    Mix.shell().info("==================================")

    case Commander.get_system_status() do
      {:ok, status} ->
        Mix.shell().info("System Status: #{status.status}")
        Mix.shell().info("Active Populations: #{status.population_count}")
        Mix.shell().info("Generation: #{status.generation}")
        Mix.shell().info("Best Fitness: #{Float.round(status.best_fitness, 3)}")
        Mix.shell().info("Average Fitness: #{Float.round(status.avg_fitness, 3)}")
        Mix.shell().info("Genetic Diversity: #{Float.round(status.diversity, 3)}")

      {:error, :not_running} ->
        Mix.shell().info("Status: NOT RUNNING")
        Mix.shell().info("")
        Mix.shell().info("Use `mix genetics.start` to initialize genetic evolution")

      {:error, reason} ->
        Mix.shell().error("Error getting status: #{reason}")
    end
  end

  @impl Mix.Task
  def run(["start"]) do
    Mix.shell().info("🧬 Initializing Genetic Evolution System...")

    case Commander.start_link([]) do
      {:ok, _pid} ->
        Mix.shell().info("✅ Genetic Evolution System started successfully")
        Mix.shell().info("   Ready for post-COSMIC advancement")

      {:error, {:already_started, _pid}} ->
        Mix.shell().info("✅ Genetic Evolution System already running")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to start: #{reason}")
    end
  end

  @impl Mix.Task
  def run(["evolve"]) do
    Mix.shell().info("🧬 Executing Evolution Cycle...")

    case Commander.evolve() do
      {:ok, result} ->
        Mix.shell().info("✅ Evolution cycle completed")
        Mix.shell().info("   Generation: #{result.generation}")
        Mix.shell().info("   Population Size: #{result.population_size}")
        Mix.shell().info("   Best Fitness: #{Float.round(result.best_fitness, 3)}")
        Mix.shell().info("   Improvement: +#{Float.round(result.fitness_improvement * 100, 1)}%")

      {:error, :not_running} ->
        Mix.shell().error("❌ Genetic system not running. Use `mix genetics.start` first.")

      {:error, reason} ->
        Mix.shell().error("❌ Evolution failed: #{reason}")
    end
  end

  @impl Mix.Task
  def run(["simulate"]) do
    Mix.shell().info("🧬 Running Evolution Simulation...")

    params = %{
      generations: 20,
      population_size: 50,
      mutation_rate: 0.05,
      crossover_rate: 0.8,
      elitism: true
    }

    case Commander.run_simulation(params) do
      {:ok, results} ->
        Mix.shell().info("✅ Simulation completed")
        Mix.shell().info("   Generations: #{results.generations}")
        Mix.shell().info("   Final Population: #{results.final_population_size}")
        Mix.shell().info("   Final Best Fitness: #{Float.round(results.final_best_fitness, 3)}")

        Mix.shell().info(
          "   Total Improvement: +#{Float.round(results.total_improvement * 100, 1)}%"
        )

        Mix.shell().info("   Duration: #{results.duration_ms}ms")

        if results.convergence_achieved do
          Mix.shell().info("🎯 CONVERGENCE ACHIEVED - Optimal solution found!")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Simulation failed: #{reason}")
    end
  end

  @impl Mix.Task
  def run(["population"]) do
    Mix.shell().info("🧬 Current Population Status")
    Mix.shell().info("===========================")

    case Commander.get_population_health() do
      {:ok, health} ->
        Mix.shell().info("Population Size: #{health.size}")
        Mix.shell().info("Generation: #{health.generation}")
        Mix.shell().info("Average Fitness: #{Float.round(health.avg_fitness, 3)}")
        Mix.shell().info("Max Fitness: #{Float.round(health.max_fitness, 3)}")
        Mix.shell().info("Min Fitness: #{Float.round(health.min_fitness, 3)}")
        Mix.shell().info("Diversity Index: #{Float.round(health.diversity, 3)}")
        Mix.shell().info("Health Score: #{Float.round(health.health_score, 3)}")

        Mix.shell().info("")
        Mix.shell().info("Age Distribution:")
        Mix.shell().info("  Min Age: #{health.age_distribution.min_age}")
        Mix.shell().info("  Max Age: #{health.age_distribution.max_age}")
        Mix.shell().info("  Avg Age: #{Float.round(health.age_distribution.avg_age, 1)}")

      {:error, :not_running} ->
        Mix.shell().info("Population: NOT ACTIVE")
        Mix.shell().info("Use `mix genetics.start` to initialize")

      {:error, reason} ->
        Mix.shell().error("Error getting population health: #{reason}")
    end
  end

  @impl Mix.Task
  def run(["best"]) do
    Mix.shell().info("🧬 Best Performing Individuals")
    Mix.shell().info("==============================")

    case Commander.get_best_individuals(5) do
      {:ok, individuals} ->
        individuals
        |> Enum.with_index(1)
        |> Enum.each(fn {individual, rank} ->
          Mix.shell().info("#{rank}. ID: #{individual.id}")
          Mix.shell().info("   Fitness: #{Float.round(individual.fitness, 3)}")
          Mix.shell().info("   Age: #{individual.age}")
          Mix.shell().info("   Generation: #{individual.generation}")
          Mix.shell().info("   Chromosomes: #{length(individual.chromosomes)}")
          Mix.shell().info("   Mutations: #{individual.mutation_count}")
          Mix.shell().info("")
        end)

      {:error, :not_running} ->
        Mix.shell().info("No individuals available - system not running")

      {:error, reason} ->
        Mix.shell().error("Error getting best individuals: #{reason}")
    end
  end

  @impl Mix.Task
  def run([]) do
    Mix.shell().info("""
    🧬 Genetic Evolution System - Post-COSMIC Advancement

    Available commands:
      mix genetics.status      # System status and metrics
      mix genetics.start       # Initialize genetic evolution
      mix genetics.evolve      # Run single evolution cycle
      mix genetics.simulate    # Run complete simulation
      mix genetics.population  # Population health metrics
      mix genetics.best        # Show top performers

    Post-COSMIC Platform Evolution:
      The platform has achieved 12/13 perfect quality domains.
      Genetic evolution enables advancement beyond traditional metrics
      through self-optimization and emergent capabilities.
    """)
  end

  @impl Mix.Task
  def run(args) do
    Mix.shell().error("Unknown genetics command: #{Enum.join(args, " ")}")
    Mix.shell().info("Run `mix genetics` for available commands")
  end
end
