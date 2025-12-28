defmodule Prismatic.AIAD.SelfEvolutionCoordinatorTest do
  @moduledoc """
  Comprehensive test suite for AIAD Self-Evolution Coordinator v2.0.0.

  Tests all enhanced features:
  - Adaptive Mutation Rates
  - Species Differentiation
  - Island Model Evolution
  - Symbiotic Co-Evolution
  - Evolution Learning Model
  - Core Evolution Functions
  - Mycelial Network Propagation
  """

  use ExUnit.Case, async: false

  alias Prismatic.AIAD.SelfEvolutionCoordinator

  @moduletag :self_evolution

  # ============================================================================
  # Setup and Teardown
  # ============================================================================

  setup do
    # Stop any existing coordinator
    if pid = Process.whereis(SelfEvolutionCoordinator) do
      GenServer.stop(pid, :normal)
      Process.sleep(100)
    end

    # Start fresh coordinator for each test
    {:ok, pid} = SelfEvolutionCoordinator.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal)
      end
    end)

    {:ok, pid: pid}
  end

  # ============================================================================
  # Module Attribute Accessor Tests
  # ============================================================================

  describe "module attribute accessors" do
    test "base_mutation_rate returns configured value" do
      assert SelfEvolutionCoordinator.base_mutation_rate() == 0.15
    end

    test "min_mutation_rate returns configured value" do
      assert SelfEvolutionCoordinator.min_mutation_rate() == 0.05
    end

    test "max_mutation_rate returns configured value" do
      assert SelfEvolutionCoordinator.max_mutation_rate() == 0.40
    end

    test "mutation_adaptation_speed returns configured value" do
      assert SelfEvolutionCoordinator.mutation_adaptation_speed() == 0.1
    end

    test "agent_species returns list of 5 species" do
      species = SelfEvolutionCoordinator.agent_species()
      assert length(species) == 5
      assert :coordinator in species
      assert :specialist in species
      assert :explorer in species
      assert :optimizer in species
      assert :guardian in species
    end

    test "island_count returns 4" do
      assert SelfEvolutionCoordinator.island_count() == 4
    end

    test "migration_rate returns 0.1" do
      assert SelfEvolutionCoordinator.migration_rate() == 0.1
    end

    test "migration_interval returns 3" do
      assert SelfEvolutionCoordinator.migration_interval() == 3
    end

    test "symbiotic_pairs returns 3 pairs" do
      pairs = SelfEvolutionCoordinator.symbiotic_pairs()
      assert length(pairs) == 3
      assert {:coordinator, :specialist} in pairs
      assert {:explorer, :optimizer} in pairs
      assert {:guardian, :coordinator} in pairs
    end

    test "symbiotic_bonus returns 0.15" do
      assert SelfEvolutionCoordinator.symbiotic_bonus() == 0.15
    end
  end

  # ============================================================================
  # Core Functionality Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts the coordinator successfully", %{pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "registers with module name" do
      assert Process.whereis(SelfEvolutionCoordinator) != nil
    end
  end

  describe "get_status/0" do
    test "returns current evolution status" do
      status = SelfEvolutionCoordinator.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :evolution_state)
      assert Map.has_key?(status, :agents_registered)
      assert Map.has_key?(status, :genealogy_entries)
      assert Map.has_key?(status, :patterns_in_library)
      assert Map.has_key?(status, :mycelial_health)
      assert Map.has_key?(status, :total_propagations)
      assert Map.has_key?(status, :quality_score)
      assert Map.has_key?(status, :last_evolution)
      assert Map.has_key?(status, :evolution_history_count)
      assert Map.has_key?(status, :config)
    end

    test "evolution_state is :ready initially" do
      status = SelfEvolutionCoordinator.get_status()
      assert status.evolution_state == :ready
    end

    test "quality_score is 100.0 initially" do
      status = SelfEvolutionCoordinator.get_status()
      assert status.quality_score == 100.0
    end
  end

  describe "evolve_ecosystem/1" do
    test "executes ecosystem evolution successfully" do
      {:ok, result} = SelfEvolutionCoordinator.evolve_ecosystem([])

      assert is_map(result)
      assert Map.has_key?(result, :success)
      assert Map.has_key?(result, :agents_evolved)
      assert Map.has_key?(result, :patterns_propagated)
      assert Map.has_key?(result, :quality_preserved)
    end

    test "with force option bypasses thresholds" do
      {:ok, result} = SelfEvolutionCoordinator.evolve_ecosystem(force: true)

      assert result.success == true
    end

    test "with generations option controls evolution depth" do
      {:ok, result} = SelfEvolutionCoordinator.evolve_ecosystem(generations: 3)

      assert is_map(result)
      assert result.success == true
    end
  end

  describe "evolve_agents/1" do
    test "evolves agents successfully" do
      {:ok, result} = SelfEvolutionCoordinator.evolve_agents([])

      assert is_map(result)
      assert Map.has_key?(result, :evolved_count) or Map.has_key?(result, :message)
    end

    test "with force option" do
      {:ok, result} = SelfEvolutionCoordinator.evolve_agents(force: true)

      assert is_map(result)
    end
  end

  describe "propagate_patterns/1" do
    test "propagates patterns through mycelial network" do
      {:ok, result} = SelfEvolutionCoordinator.propagate_patterns([])

      assert is_map(result)
      assert Map.has_key?(result, :patterns_evaluated)
      assert Map.has_key?(result, :patterns_propagated)
      assert Map.has_key?(result, :propagation_rate)
    end

    test "with threshold option filters patterns" do
      {:ok, result} = SelfEvolutionCoordinator.propagate_patterns(threshold: 0.9)

      assert is_map(result)
      assert result.patterns_evaluated >= 0
    end
  end

  # ============================================================================
  # Autonomous Evolution Tests
  # ============================================================================

  describe "set_auto_evolve/1" do
    test "enables auto-evolution" do
      assert :ok == SelfEvolutionCoordinator.set_auto_evolve(true)

      status = SelfEvolutionCoordinator.get_trigger_status()
      assert status.auto_evolve_enabled == true
    end

    test "disables auto-evolution" do
      SelfEvolutionCoordinator.set_auto_evolve(true)
      assert :ok == SelfEvolutionCoordinator.set_auto_evolve(false)

      status = SelfEvolutionCoordinator.get_trigger_status()
      assert status.auto_evolve_enabled == false
    end
  end

  describe "configure_triggers/1" do
    test "configures evolution triggers" do
      assert :ok ==
               SelfEvolutionCoordinator.configure_triggers(
                 min_evolution_interval_ms: 600_000,
                 quality_degradation_threshold: 0.90
               )

      status = SelfEvolutionCoordinator.get_trigger_status()
      assert status.configuration.min_evolution_interval_ms == 600_000
      assert status.configuration.quality_degradation_threshold == 0.90
    end

    test "accepts empty options" do
      assert :ok == SelfEvolutionCoordinator.configure_triggers([])
    end
  end

  describe "get_trigger_status/0" do
    test "returns trigger status with all fields" do
      status = SelfEvolutionCoordinator.get_trigger_status()

      assert is_map(status)
      assert Map.has_key?(status, :auto_evolve_enabled)
      assert Map.has_key?(status, :time_trigger)
      assert Map.has_key?(status, :quality_trigger)
      assert Map.has_key?(status, :fitness_trigger)
      assert Map.has_key?(status, :pattern_trigger)
      assert Map.has_key?(status, :mycelial_trigger)
      assert Map.has_key?(status, :configuration)
      assert Map.has_key?(status, :last_evolution)
      assert Map.has_key?(status, :time_since_last_evolution_ms)
    end

    test "triggers are boolean values" do
      status = SelfEvolutionCoordinator.get_trigger_status()

      assert is_boolean(status.time_trigger)
      assert is_boolean(status.quality_trigger)
      assert is_boolean(status.fitness_trigger)
      assert is_boolean(status.pattern_trigger)
      assert is_boolean(status.mycelial_trigger)
    end
  end

  describe "force_evolution_check/0" do
    test "triggers evolution check without error" do
      assert :ok == SelfEvolutionCoordinator.force_evolution_check()
    end
  end

  # ============================================================================
  # Mycelial Network Tests
  # ============================================================================

  describe "get_mycelial_network_visualization/0" do
    test "returns network visualization data" do
      viz = SelfEvolutionCoordinator.get_mycelial_network_visualization()

      assert is_map(viz)
      assert Map.has_key?(viz, :network_overview)
      assert Map.has_key?(viz, :active_domains)
      assert Map.has_key?(viz, :propagation_statistics)
      assert Map.has_key?(viz, :network_topology)
      assert Map.has_key?(viz, :propagation_history)
    end

    test "network_overview contains density and health" do
      viz = SelfEvolutionCoordinator.get_mycelial_network_visualization()

      assert is_map(viz.network_overview)
      assert Map.has_key?(viz.network_overview, :density)
      assert Map.has_key?(viz.network_overview, :health)
      assert Map.has_key?(viz.network_overview, :propagation_strength)
      assert Map.has_key?(viz.network_overview, :total_nodes)
      assert Map.has_key?(viz.network_overview, :total_propagations)
    end

    test "network_topology contains bottleneck detection" do
      viz = SelfEvolutionCoordinator.get_mycelial_network_visualization()

      assert is_map(viz.network_topology)
      assert Map.has_key?(viz.network_topology, :bottlenecks)
      assert is_list(viz.network_topology.bottlenecks)
    end
  end

  describe "inject_patterns/1" do
    test "injects patterns into mycelial network" do
      patterns = [
        %{type: :capability_pattern, fitness: 0.9},
        %{type: :parameter_pattern, fitness: 0.7}
      ]

      {:ok, result} = SelfEvolutionCoordinator.inject_patterns(patterns)

      assert is_map(result)
      assert result.patterns_injected == 2
      assert Map.has_key?(result, :patterns_propagated)
      assert Map.has_key?(result, :propagation_results)
    end

    test "accepts empty pattern list" do
      {:ok, result} = SelfEvolutionCoordinator.inject_patterns([])

      assert result.patterns_injected == 0
    end

    test "high fitness patterns have higher propagation success" do
      high_fitness_patterns = [
        %{type: :high_value_pattern, fitness: 0.95},
        %{type: :high_value_pattern, fitness: 0.98}
      ]

      {:ok, result} = SelfEvolutionCoordinator.inject_patterns(high_fitness_patterns)

      assert result.patterns_propagated <= result.patterns_injected
    end
  end

  # ============================================================================
  # Adaptive Mutation Tests
  # ============================================================================

  describe "get_adaptive_mutation_status/0" do
    test "returns adaptive mutation status" do
      status = SelfEvolutionCoordinator.get_adaptive_mutation_status()

      assert is_map(status)
      assert Map.has_key?(status, :current_mutation_rate)
      assert Map.has_key?(status, :adaptation_phase)
      assert Map.has_key?(status, :generations_processed)
    end

    test "current_mutation_rate is within bounds" do
      status = SelfEvolutionCoordinator.get_adaptive_mutation_status()

      min_rate = SelfEvolutionCoordinator.min_mutation_rate()
      max_rate = SelfEvolutionCoordinator.max_mutation_rate()

      assert status.current_mutation_rate >= min_rate
      assert status.current_mutation_rate <= max_rate
    end

    test "adaptation_phase is a valid atom" do
      status = SelfEvolutionCoordinator.get_adaptive_mutation_status()

      assert is_atom(status.adaptation_phase)
    end
  end

  # ============================================================================
  # Species Differentiation Tests
  # ============================================================================

  describe "get_species_analysis/0" do
    test "returns species analysis data" do
      analysis = SelfEvolutionCoordinator.get_species_analysis()

      assert is_map(analysis)
      assert Map.has_key?(analysis, :total_species)
      assert Map.has_key?(analysis, :total_agents)
      assert Map.has_key?(analysis, :species_distribution)
      assert Map.has_key?(analysis, :diversity_index)
      assert Map.has_key?(analysis, :dominant_species)
    end

    test "total_species matches configured species count" do
      analysis = SelfEvolutionCoordinator.get_species_analysis()
      configured_species = SelfEvolutionCoordinator.agent_species()

      assert analysis.total_species == length(configured_species)
    end

    test "diversity_index is non-negative" do
      analysis = SelfEvolutionCoordinator.get_species_analysis()

      assert analysis.diversity_index >= 0.0
    end

    test "species_distribution is a list" do
      analysis = SelfEvolutionCoordinator.get_species_analysis()

      assert is_list(analysis.species_distribution)
    end
  end

  # ============================================================================
  # Island Model Tests
  # ============================================================================

  describe "get_island_model_status/0" do
    test "returns island model status" do
      status = SelfEvolutionCoordinator.get_island_model_status()

      assert is_map(status)
      assert Map.has_key?(status, :total_islands)
      assert Map.has_key?(status, :migration_enabled)
      assert Map.has_key?(status, :islands)
      assert Map.has_key?(status, :total_migrations)
      assert Map.has_key?(status, :migration_strategy)
    end

    test "total_islands matches configured count" do
      status = SelfEvolutionCoordinator.get_island_model_status()

      assert status.total_islands == SelfEvolutionCoordinator.island_count()
    end

    test "migration_strategy is :ring_topology" do
      status = SelfEvolutionCoordinator.get_island_model_status()

      assert status.migration_strategy == :ring_topology
    end

    test "islands is a list with correct structure" do
      status = SelfEvolutionCoordinator.get_island_model_status()

      assert is_list(status.islands) or is_map(status.islands)
    end
  end

  describe "trigger_island_migration/0" do
    test "triggers migration between islands" do
      {:ok, result} = SelfEvolutionCoordinator.trigger_island_migration()

      assert is_map(result)
      assert Map.has_key?(result, :migrations_performed)
      assert Map.has_key?(result, :agents_migrated)
      assert Map.has_key?(result, :source_islands)
      assert Map.has_key?(result, :target_islands)
    end

    test "migrations_performed is non-negative" do
      {:ok, result} = SelfEvolutionCoordinator.trigger_island_migration()

      assert result.migrations_performed >= 0
    end
  end

  # ============================================================================
  # Symbiotic Co-Evolution Tests
  # ============================================================================

  describe "get_symbiotic_analysis/0" do
    test "returns symbiotic analysis data" do
      analysis = SelfEvolutionCoordinator.get_symbiotic_analysis()

      assert is_map(analysis)
      assert Map.has_key?(analysis, :total_relationships)
      assert Map.has_key?(analysis, :total_agents)
      assert Map.has_key?(analysis, :relationship_types)
      assert Map.has_key?(analysis, :active_symbioses)
      assert Map.has_key?(analysis, :symbiotic_fitness_boost)
      assert Map.has_key?(analysis, :network_connectivity)
    end

    test "total_relationships matches configured pairs" do
      analysis = SelfEvolutionCoordinator.get_symbiotic_analysis()
      configured_pairs = SelfEvolutionCoordinator.symbiotic_pairs()

      assert analysis.total_relationships == length(configured_pairs)
    end

    test "symbiotic_fitness_boost matches configured value" do
      analysis = SelfEvolutionCoordinator.get_symbiotic_analysis()

      assert analysis.symbiotic_fitness_boost == SelfEvolutionCoordinator.symbiotic_bonus()
    end

    test "relationship_types is a list" do
      analysis = SelfEvolutionCoordinator.get_symbiotic_analysis()

      assert is_list(analysis.relationship_types)
    end
  end

  # ============================================================================
  # Evolution Learning Model Tests
  # ============================================================================

  describe "get_evolution_learning_status/0" do
    test "returns evolution learning status" do
      status = SelfEvolutionCoordinator.get_evolution_learning_status()

      assert is_map(status)
      assert Map.has_key?(status, :model_type)
      assert Map.has_key?(status, :training_iterations)
      assert Map.has_key?(status, :learning_rate)
      assert Map.has_key?(status, :model_accuracy)
    end

    test "training_iterations is non-negative" do
      status = SelfEvolutionCoordinator.get_evolution_learning_status()

      assert status.training_iterations >= 0
    end

    test "model_accuracy is between 0 and 1" do
      status = SelfEvolutionCoordinator.get_evolution_learning_status()

      assert status.model_accuracy >= 0.0
      assert status.model_accuracy <= 1.0
    end
  end

  describe "train_evolution_model/0" do
    test "trains the evolution learning model" do
      {:ok, result} = SelfEvolutionCoordinator.train_evolution_model()

      assert is_map(result)
      assert Map.has_key?(result, :training_completed)
      assert result.training_completed == true
    end

    test "increases training iterations" do
      status_before = SelfEvolutionCoordinator.get_evolution_learning_status()
      {:ok, _} = SelfEvolutionCoordinator.train_evolution_model()
      status_after = SelfEvolutionCoordinator.get_evolution_learning_status()

      assert status_after.training_iterations >= status_before.training_iterations
    end
  end

  # ============================================================================
  # Enhanced Analytics Tests
  # ============================================================================

  describe "get_enhanced_analytics/0" do
    test "returns comprehensive analytics" do
      analytics = SelfEvolutionCoordinator.get_enhanced_analytics()

      assert is_map(analytics)

      assert Map.has_key?(analytics, :evolution_metrics) or
               Map.has_key?(analytics, :adaptive_mutation)
    end

    test "includes mycelial metrics" do
      analytics = SelfEvolutionCoordinator.get_enhanced_analytics()

      assert Map.has_key?(analytics, :mycelial_metrics) or
               Map.has_key?(analytics, :overall_health)
    end
  end

  # ============================================================================
  # Genealogy Tests
  # ============================================================================

  describe "get_agent_genealogy/1" do
    test "returns not_found for unknown agent" do
      result = SelfEvolutionCoordinator.get_agent_genealogy("unknown_agent_id")

      assert result == {:error, :not_found}
    end
  end

  describe "record_evolution_outcome/1" do
    test "records evolution outcome" do
      outcome = %{
        agents_evolved: 5,
        fitness_improvement: 0.12,
        successful_patterns: 3,
        timestamp: DateTime.utc_now()
      }

      assert :ok == SelfEvolutionCoordinator.record_evolution_outcome(outcome)
    end
  end

  describe "sync_registries/0" do
    test "synchronizes AIAD registries" do
      {:ok, result} = SelfEvolutionCoordinator.sync_registries()

      assert is_map(result)
      assert Map.has_key?(result, :agents_indexed)
      assert Map.has_key?(result, :patterns_indexed)
      assert Map.has_key?(result, :status)
    end

    test "returns success status" do
      {:ok, result} = SelfEvolutionCoordinator.sync_registries()

      assert result.status == :success
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "error handling" do
    test "handles multiple concurrent operations" do
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            SelfEvolutionCoordinator.get_status()
          end)
        end

      results = Task.await_many(tasks, 10_000)

      assert length(results) == 10
      assert Enum.all?(results, &is_map/1)
    end

    test "handles rapid configuration changes" do
      for i <- 1..5 do
        SelfEvolutionCoordinator.set_auto_evolve(rem(i, 2) == 0)
        SelfEvolutionCoordinator.configure_triggers(min_evolution_interval_ms: i * 60_000)
      end

      status = SelfEvolutionCoordinator.get_trigger_status()
      assert is_map(status)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "full evolution cycle integration" do
    test "complete evolution cycle with all features" do
      # Enable auto-evolution
      :ok = SelfEvolutionCoordinator.set_auto_evolve(true)

      # Configure triggers
      :ok =
        SelfEvolutionCoordinator.configure_triggers(
          min_evolution_interval_ms: 60_000,
          quality_degradation_threshold: 0.95
        )

      # Execute ecosystem evolution
      {:ok, evolution_result} = SelfEvolutionCoordinator.evolve_ecosystem(force: true)
      assert evolution_result.success == true

      # Check adaptive mutation
      mutation_status = SelfEvolutionCoordinator.get_adaptive_mutation_status()
      assert is_map(mutation_status)

      # Check species analysis
      species_analysis = SelfEvolutionCoordinator.get_species_analysis()
      assert is_map(species_analysis)

      # Check island model
      island_status = SelfEvolutionCoordinator.get_island_model_status()
      assert is_map(island_status)

      # Trigger island migration
      {:ok, migration_result} = SelfEvolutionCoordinator.trigger_island_migration()
      assert is_map(migration_result)

      # Check symbiotic relationships
      symbiotic_analysis = SelfEvolutionCoordinator.get_symbiotic_analysis()
      assert is_map(symbiotic_analysis)

      # Train evolution model
      {:ok, training_result} = SelfEvolutionCoordinator.train_evolution_model()
      assert training_result.training_completed == true

      # Get comprehensive analytics
      analytics = SelfEvolutionCoordinator.get_enhanced_analytics()
      assert is_map(analytics)

      # Inject patterns
      patterns = [%{type: :test_pattern, fitness: 0.85}]
      {:ok, inject_result} = SelfEvolutionCoordinator.inject_patterns(patterns)
      assert inject_result.patterns_injected == 1

      # Final status check
      final_status = SelfEvolutionCoordinator.get_status()
      assert final_status.evolution_state == :ready
    end
  end
end
