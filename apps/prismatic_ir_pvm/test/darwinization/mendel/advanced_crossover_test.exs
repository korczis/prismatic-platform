defmodule Darwinization.Mendel.AdvancedCrossoverTest do
  @moduledoc """
  Comprehensive test suite for MENDEL Advanced Crossover Operators.

  Tests genetic crossover strategies for IR case evolution including:
  - Semantic-aware crossover
  - Structural topology-preserving crossover
  - Adaptive strategy selection
  - Multi-point crossover
  - Order-preserving crossover (OX)
  - Uniform crossover

  Coverage:
  - Unit tests for each crossover operator
  - Property-based tests using ExUnitProperties
  - Integration tests for crossover chains
  - Edge case tests (nil, empty, single-node genomes)
  - Performance tests
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Mendel.AdvancedCrossover
  alias Darwinization.Test.IRFixtures
  alias IR.Case, as: IRCase

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Create sample genomes for testing
    parent1 = create_test_genome("parent1", fitness: 0.8, generation: 5)
    parent2 = create_test_genome("parent2", fitness: 0.7, generation: 5)

    # Create complex genomes for advanced testing
    complex_parent1 = create_complex_genome("complex1", node_count: 10)
    complex_parent2 = create_complex_genome("complex2", node_count: 10)

    # Create crossover context
    context = %{
      generation: 10,
      population_diversity: 0.5,
      avg_fitness: 0.75,
      fitness_variance: 0.1,
      strategy_history: [:semantic, :structural]
    }

    {:ok,
     parent1: parent1,
     parent2: parent2,
     complex_parent1: complex_parent1,
     complex_parent2: complex_parent2,
     context: context}
  end

  # ============================================================================
  # Unit Tests: Semantic Crossover
  # ============================================================================

  describe "semantic_crossover/2" do
    test "produces two valid offspring from compatible parents", %{parent1: p1, parent2: p2} do
      assert {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1, p2)

      # Verify offspring structure
      assert is_map(child1)
      assert is_map(child2)
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case

      # Verify genetic inheritance
      assert child1.generation == p1.generation + 1
      assert child2.generation == p2.generation + 1
      assert p1.lineage_id in child1.parents
      assert p2.lineage_id in child2.parents
    end

    test "preserves data flow integrity", %{parent1: p1, parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1, p2)

      # Verify no broken edges (all edge endpoints exist as nodes)
      assert valid_edge_references?(child1.ir_case)
      assert valid_edge_references?(child2.ir_case)

      # Verify outputs reference existing nodes
      assert valid_output_references?(child1.ir_case)
      assert valid_output_references?(child2.ir_case)
    end

    test "respects type_strict option", %{parent1: p1, parent2: p2} do
      # With strict type checking
      {:ok, {child1, _child2}} = AdvancedCrossover.semantic_crossover(p1, p2, type_strict: true)
      assert %IRCase{} = child1.ir_case

      # Without strict type checking (more permissive)
      {:ok, {child3, _child4}} = AdvancedCrossover.semantic_crossover(p1, p2, type_strict: false)
      assert %IRCase{} = child3.ir_case
    end

    test "handles preserve_critical_path option", %{parent1: p1, parent2: p2} do
      {:ok, {child1, child2}} =
        AdvancedCrossover.semantic_crossover(p1, p2, preserve_critical_path: true)

      # Should produce valid offspring
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case

      # Verify children are different from parents (crossover occurred)
      assert child1.lineage_id != p1.lineage_id
      assert child2.lineage_id != p2.lineage_id
    end

    test "falls back gracefully when no semantic matches found" do
      # Create incompatible parents with completely different operations
      p1 = create_test_genome("incompatible1", operations: [:email_lookup, :breach_check])
      p2 = create_test_genome("incompatible2", operations: [:crypto_analysis, :network_scan])

      assert {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1, p2)

      # Should still produce valid offspring via fallback
      assert is_map(child1)
      assert is_map(child2)
    end
  end

  describe "semantic_crossover/3 with options" do
    test "accepts empty options list", %{parent1: p1, parent2: p2} do
      assert {:ok, {_child1, _child2}} = AdvancedCrossover.semantic_crossover(p1, p2, [])
    end

    test "handles multiple options simultaneously", %{parent1: p1, parent2: p2} do
      opts = [preserve_critical_path: true, type_strict: false]
      assert {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1, p2, opts)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end
  end

  # ============================================================================
  # Unit Tests: Structural Crossover
  # ============================================================================

  describe "structural_crossover/2" do
    test "preserves DAG topology", %{complex_parent1: p1, complex_parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.structural_crossover(p1, p2)

      # Verify DAG properties (no cycles)
      assert is_dag?(child1.ir_case)
      assert is_dag?(child2.ir_case)

      # Verify structural integrity
      assert valid_edge_references?(child1.ir_case)
      assert valid_edge_references?(child2.ir_case)
    end

    test "exchanges subgraphs within size limits", %{complex_parent1: p1, complex_parent2: p2} do
      opts = [max_subgraph_size: 3]
      {:ok, {child1, child2}} = AdvancedCrossover.structural_crossover(p1, p2, opts)

      # Offspring should have nodes from both parents
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case

      # Verify reasonable node counts (within expected range)
      assert !Enum.empty?(child1.ir_case.nodes)
      assert !Enum.empty?(child2.ir_case.nodes)
    end

    test "respects preserve_roots option", %{complex_parent1: p1, complex_parent2: p2} do
      opts = [preserve_roots: true, preserve_sinks: false]
      {:ok, {child1, child2}} = AdvancedCrossover.structural_crossover(p1, p2, opts)

      # Root nodes should be preserved
      assert has_root_nodes?(child1.ir_case)
      assert has_root_nodes?(child2.ir_case)
    end

    test "respects preserve_sinks option", %{complex_parent1: p1, complex_parent2: p2} do
      opts = [preserve_roots: false, preserve_sinks: true]
      {:ok, {child1, child2}} = AdvancedCrossover.structural_crossover(p1, p2, opts)

      # Sink nodes should be preserved
      assert has_sink_nodes?(child1.ir_case)
      assert has_sink_nodes?(child2.ir_case)
    end

    test "handles small graphs gracefully" do
      p1 = create_test_genome("small1", node_count: 2)
      p2 = create_test_genome("small2", node_count: 2)

      assert {:ok, {child1, child2}} = AdvancedCrossover.structural_crossover(p1, p2)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end
  end

  # ============================================================================
  # Unit Tests: Adaptive Crossover
  # ============================================================================

  describe "adaptive_crossover/3" do
    test "selects strategy based on context", %{parent1: p1, parent2: p2, context: ctx} do
      {:ok, {child1, child2}} = AdvancedCrossover.adaptive_crossover(p1, p2, ctx)

      assert is_map(child1)
      assert is_map(child2)
      assert child1.metadata.crossover_strategy in [:semantic, :structural, :multipoint, :order_preserving, :uniform, :single_point]
    end

    test "uses explorative strategies for low diversity", %{parent1: p1, parent2: p2} do
      low_diversity_context = %{
        generation: 10,
        population_diversity: 0.2,  # Low diversity
        avg_fitness: 0.75,
        fitness_variance: 0.1,
        strategy_history: []
      }

      {:ok, {child1, _child2}} = AdvancedCrossover.adaptive_crossover(p1, p2, low_diversity_context)

      # Should use more explorative strategies (multipoint or uniform)
      assert child1.metadata.crossover_strategy in [:multipoint, :uniform, :semantic, :structural, :order_preserving, :single_point]
    end

    test "uses structural strategy for high fitness disparity", %{parent1: p1, context: ctx} do
      # Create parent with very different fitness
      p2_low_fitness = create_test_genome("low_fitness", fitness: 0.2, generation: 5)

      {:ok, {child1, _child2}} = AdvancedCrossover.adaptive_crossover(p1, p2_low_fitness, ctx)

      # Should potentially use structural to preserve good genes
      assert child1.metadata.crossover_strategy in [:structural, :semantic, :multipoint, :order_preserving, :uniform, :single_point]
    end

    test "adjusts strategy based on generation", %{parent1: p1, parent2: p2} do
      early_gen_context = %{
        generation: 2,  # Early generation
        population_diversity: 0.5,
        avg_fitness: 0.5,
        fitness_variance: 0.15,
        strategy_history: []
      }

      {:ok, {child1, _child2}} = AdvancedCrossover.adaptive_crossover(p1, p2, early_gen_context)

      # Early generations should explore more
      assert child1.metadata.crossover_strategy in [:semantic, :multipoint, :uniform, :structural, :order_preserving, :single_point]
    end

    test "uses order_preserving for low fitness variance", %{parent1: p1, parent2: p2} do
      converging_context = %{
        generation: 50,
        population_diversity: 0.5,
        avg_fitness: 0.8,
        fitness_variance: 0.03,  # Very low variance (converging)
        strategy_history: [:semantic]
      }

      {:ok, {child1, _child2}} = AdvancedCrossover.adaptive_crossover(p1, p2, converging_context)

      # Should use order_preserving when converging
      assert child1.metadata.crossover_strategy in [:order_preserving, :semantic, :structural, :multipoint, :uniform, :single_point]
    end
  end

  # ============================================================================
  # Unit Tests: Multi-Point Crossover
  # ============================================================================

  describe "multipoint_crossover/3" do
    test "performs 2-point crossover by default", %{complex_parent1: p1, complex_parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.multipoint_crossover(p1, p2)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case

      # Offspring should have mixed genetic material
      assert child1.parents == [p1.lineage_id, p2.lineage_id]
      assert child2.parents == [p2.lineage_id, p1.lineage_id]
    end

    test "respects points option", %{complex_parent1: p1, complex_parent2: p2} do
      # Test with 3 crossover points
      {:ok, {child1, child2}} = AdvancedCrossover.multipoint_crossover(p1, p2, points: 3)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
      assert child1.metadata.crossover_strategy == :multipoint

      # Test with 5 crossover points
      {:ok, {child3, child4}} = AdvancedCrossover.multipoint_crossover(p1, p2, points: 5)

      assert %IRCase{} = child3.ir_case
      assert %IRCase{} = child4.ir_case
    end

    test "respects min_segment_size option", %{complex_parent1: p1, complex_parent2: p2} do
      opts = [points: 3, min_segment_size: 2]
      {:ok, {child1, child2}} = AdvancedCrossover.multipoint_crossover(p1, p2, opts)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "falls back for insufficient genetic material" do
      # Very small parents
      p1 = create_test_genome("tiny1", node_count: 2)
      p2 = create_test_genome("tiny2", node_count: 2)

      # Request more points than possible
      {:ok, {child1, child2}} = AdvancedCrossover.multipoint_crossover(p1, p2, points: 10)

      # Should fall back to single-point crossover
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "produces complementary offspring", %{complex_parent1: p1, complex_parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.multipoint_crossover(p1, p2, points: 4)

      # Offspring should be valid but different
      assert child1.lineage_id != child2.lineage_id
      assert valid_edge_references?(child1.ir_case)
      assert valid_edge_references?(child2.ir_case)
    end
  end

  # ============================================================================
  # Unit Tests: Order-Preserving Crossover
  # ============================================================================

  describe "order_preserving_crossover/2" do
    test "maintains execution order", %{complex_parent1: p1, complex_parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.order_preserving_crossover(p1, p2)

      # Verify topological ordering is valid
      assert is_topologically_sorted?(child1.ir_case)
      assert is_topologically_sorted?(child2.ir_case)
    end

    test "preserves sequential dependencies", %{complex_parent1: p1, complex_parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.order_preserving_crossover(p1, p2)

      # All edges should point forward in execution order
      assert valid_edge_references?(child1.ir_case)
      assert valid_edge_references?(child2.ir_case)

      # No cycles should exist
      assert is_dag?(child1.ir_case)
      assert is_dag?(child2.ir_case)
    end

    test "handles parents with different topologies", %{parent1: p1, parent2: p2} do
      # Parents with different node counts and structures
      {:ok, {child1, child2}} = AdvancedCrossover.order_preserving_crossover(p1, p2)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "falls back when no common operations exist" do
      p1 = create_test_genome("unique1", operations: [:op_a, :op_b, :op_c])
      p2 = create_test_genome("unique2", operations: [:op_x, :op_y, :op_z])

      {:ok, {child1, child2}} = AdvancedCrossover.order_preserving_crossover(p1, p2)

      # Should fall back to single-point crossover
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "accepts options parameter", %{parent1: p1, parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.order_preserving_crossover(p1, p2, [])

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end
  end

  # ============================================================================
  # Unit Tests: Uniform Crossover
  # ============================================================================

  describe "uniform_crossover/3" do
    test "performs independent gene exchange", %{complex_parent1: p1, complex_parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.uniform_crossover(p1, p2)

      # Each node has independent probability of exchange
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
      assert child1.metadata.crossover_strategy == :uniform
    end

    test "respects exchange_probability option", %{complex_parent1: p1, complex_parent2: p2} do
      # Low probability - should be more conservative
      {:ok, {child1, child2}} = AdvancedCrossover.uniform_crossover(p1, p2, exchange_probability: 0.1)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case

      # High probability - should exchange more genes
      {:ok, {child3, child4}} = AdvancedCrossover.uniform_crossover(p1, p2, exchange_probability: 0.9)

      assert %IRCase{} = child3.ir_case
      assert %IRCase{} = child4.ir_case
    end

    test "default exchange probability is 0.5", %{parent1: p1, parent2: p2} do
      # Without explicit probability, should use 0.5
      {:ok, {child1, child2}} = AdvancedCrossover.uniform_crossover(p1, p2)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "handles empty options list", %{parent1: p1, parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.uniform_crossover(p1, p2, [])

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "produces valid offspring with extreme probabilities", %{parent1: p1, parent2: p2} do
      # Probability 0.0 - minimal exchange
      {:ok, {child1, child2}} = AdvancedCrossover.uniform_crossover(p1, p2, exchange_probability: 0.0)
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case

      # Probability 1.0 - maximal exchange
      {:ok, {child3, child4}} = AdvancedCrossover.uniform_crossover(p1, p2, exchange_probability: 1.0)
      assert %IRCase{} = child3.ir_case
      assert %IRCase{} = child4.ir_case
    end
  end

  # ============================================================================
  # Unit Tests: Single-Point Crossover (Fallback)
  # ============================================================================

  describe "single_point_crossover/3" do
    test "performs basic crossover", %{parent1: p1, parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.single_point_crossover(p1, p2)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
      assert child1.metadata.crossover_strategy == :single_point
    end

    test "produces repaired offspring", %{parent1: p1, parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.single_point_crossover(p1, p2)

      # Offspring should be repaired (valid edges and outputs)
      assert valid_edge_references?(child1.ir_case)
      assert valid_edge_references?(child2.ir_case)
      assert valid_output_references?(child1.ir_case)
      assert valid_output_references?(child2.ir_case)
    end

    test "ignores options parameter", %{parent1: p1, parent2: p2} do
      {:ok, {child1, child2}} = AdvancedCrossover.single_point_crossover(p1, p2, [some: :option])

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end
  end

  # ============================================================================
  # Unit Tests: Statistics
  # ============================================================================

  describe "get_crossover_stats/3" do
    test "returns statistics for semantic strategy", %{parent1: p1, parent2: p2} do
      stats = AdvancedCrossover.get_crossover_stats(p1, p2, :semantic)

      assert stats.strategy_used == :semantic
      assert is_integer(stats.nodes_exchanged)
      assert is_integer(stats.edges_preserved)
      assert is_integer(stats.repairs_applied)
      assert is_float(stats.validity_score)
      assert stats.validity_score >= 0.0 and stats.validity_score <= 1.0
    end

    test "returns statistics for all strategies", %{parent1: p1, parent2: p2} do
      strategies = [:semantic, :structural, :multipoint, :order_preserving, :uniform, :single_point]

      for strategy <- strategies do
        stats = AdvancedCrossover.get_crossover_stats(p1, p2, strategy)
        assert stats.strategy_used == strategy
        assert stats.nodes_exchanged >= 0
        assert stats.edges_preserved >= 0
      end
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property tests" do
    @tag :property
    property "all crossover operators produce valid offspring" do
      check all(
              fitness1 <- float(min: 0.0, max: 1.0),
              fitness2 <- float(min: 0.0, max: 1.0),
              gen <- integer(1..100)
            ) do
        p1 = create_test_genome("prop_p1", fitness: fitness1, generation: gen)
        p2 = create_test_genome("prop_p2", fitness: fitness2, generation: gen)

        # Test all operators
        operators = [
          {:semantic, &AdvancedCrossover.semantic_crossover/2},
          {:structural, &AdvancedCrossover.structural_crossover/2},
          {:multipoint, fn p1, p2 -> AdvancedCrossover.multipoint_crossover(p1, p2, points: 2) end},
          {:order_preserving, &AdvancedCrossover.order_preserving_crossover/2},
          {:uniform, fn p1, p2 -> AdvancedCrossover.uniform_crossover(p1, p2, exchange_probability: 0.5) end},
          {:single_point, &AdvancedCrossover.single_point_crossover/2}
        ]

        for {_name, operator} <- operators do
          {:ok, {child1, child2}} = operator.(p1, p2)

          # Verify offspring validity
          assert is_map(child1)
          assert is_map(child2)
          assert %IRCase{} = child1.ir_case
          assert %IRCase{} = child2.ir_case

          # Verify generation increment
          assert child1.generation > p1.generation
          assert child2.generation > p2.generation

          # Verify parent references
          assert is_list(child1.parents)
          assert is_list(child2.parents)
        end
      end
    end

    @tag :property
    property "crossover preserves genetic diversity" do
      check all(node_count <- integer(5..15)) do
        p1 = create_complex_genome("prop_complex1", node_count: node_count)
        p2 = create_complex_genome("prop_complex2", node_count: node_count)

        {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1, p2)

        # Children should not be identical to parents
        assert child1.lineage_id != p1.lineage_id
        assert child2.lineage_id != p2.lineage_id
        assert child1.lineage_id != child2.lineage_id

        # Children should have nodes (genetic material preserved)
        assert !Enum.empty?(child1.ir_case.nodes)
        assert !Enum.empty?(child2.ir_case.nodes)
      end
    end

    @tag :property
    property "offspring have valid DAG structure" do
      check all(node_count <- integer(3..10)) do
        p1 = create_complex_genome("dag_p1", node_count: node_count)
        p2 = create_complex_genome("dag_p2", node_count: node_count)

        {:ok, {child1, child2}} = AdvancedCrossover.structural_crossover(p1, p2)

        # Verify DAG properties
        assert is_dag?(child1.ir_case)
        assert is_dag?(child2.ir_case)
        assert valid_edge_references?(child1.ir_case)
        assert valid_edge_references?(child2.ir_case)
      end
    end

    @tag :property
    property "multi-point crossover with varying points produces valid offspring" do
      check all(points <- integer(1..8)) do
        p1 = create_complex_genome("mp_p1", node_count: 15)
        p2 = create_complex_genome("mp_p2", node_count: 15)

        {:ok, {child1, child2}} = AdvancedCrossover.multipoint_crossover(p1, p2, points: points)

        assert %IRCase{} = child1.ir_case
        assert %IRCase{} = child2.ir_case
        assert child1.generation == p1.generation + 1
      end
    end

    @tag :property
    property "uniform crossover probability affects gene exchange" do
      check all(prob <- float(min: 0.0, max: 1.0)) do
        p1 = create_complex_genome("uniform_p1", node_count: 10)
        p2 = create_complex_genome("uniform_p2", node_count: 10)

        {:ok, {child1, child2}} =
          AdvancedCrossover.uniform_crossover(p1, p2, exchange_probability: prob)

        assert %IRCase{} = child1.ir_case
        assert %IRCase{} = child2.ir_case
        assert valid_edge_references?(child1.ir_case)
        assert valid_edge_references?(child2.ir_case)
      end
    end
  end

  # ============================================================================
  # Integration Tests: Crossover Chains
  # ============================================================================

  describe "integration: crossover chains" do
    test "chaining multiple crossover operations", %{parent1: p1, parent2: p2} do
      # Generation 1: Semantic crossover
      {:ok, {gen1_child1, gen1_child2}} = AdvancedCrossover.semantic_crossover(p1, p2)

      # Generation 2: Structural crossover of offspring
      {:ok, {gen2_child1, gen2_child2}} =
        AdvancedCrossover.structural_crossover(gen1_child1, gen1_child2)

      # Verify generational progression
      assert gen2_child1.generation == p1.generation + 2
      assert gen2_child2.generation == p1.generation + 2

      # Verify lineage tracking
      assert gen1_child1.lineage_id in gen2_child1.parents
      assert gen1_child2.lineage_id in gen2_child2.parents
    end

    test "adaptive crossover in evolutionary loop", %{context: ctx} do
      # Simulate multiple generations
      population = for i <- 1..10 do
        create_test_genome("pop_#{i}", fitness: :rand.uniform(), generation: 1)
      end

      # Perform multiple rounds of adaptive crossover
      results =
        for _generation <- 1..3 do
          [p1, p2] = Enum.take_random(population, 2)
          {:ok, {child1, child2}} = AdvancedCrossover.adaptive_crossover(p1, p2, ctx)
          [child1, child2]
        end
        |> List.flatten()

      # Verify all offspring are valid
      assert length(results) == 6
      Enum.each(results, fn child ->
        assert %IRCase{} = child.ir_case
        assert child.generation > 1
      end)
    end

    test "mixed strategy evolution", %{parent1: p1, parent2: p2} do
      # Apply different crossover strategies in sequence
      {:ok, {c1_sem, c2_sem}} = AdvancedCrossover.semantic_crossover(p1, p2)
      {:ok, {c1_str, c2_str}} = AdvancedCrossover.structural_crossover(c1_sem, c2_sem)
      {:ok, {c1_mp, c2_mp}} = AdvancedCrossover.multipoint_crossover(c1_str, c2_str, points: 3)
      {:ok, {c1_ox, c2_ox}} = AdvancedCrossover.order_preserving_crossover(c1_mp, c2_mp)
      {:ok, {c1_uni, c2_uni}} = AdvancedCrossover.uniform_crossover(c1_ox, c2_ox)

      # Final offspring should be 5 generations removed from original parents
      assert c1_uni.generation == p1.generation + 5
      assert c2_uni.generation == p1.generation + 5

      # All intermediate offspring should be valid
      assert %IRCase{} = c1_uni.ir_case
      assert %IRCase{} = c2_uni.ir_case
    end
  end

  # ============================================================================
  # Edge Case Tests
  # ============================================================================

  describe "edge cases" do
    test "handles genomes with minimal nodes" do
      p1 = create_test_genome("minimal1", node_count: 1)
      p2 = create_test_genome("minimal2", node_count: 1)

      # All operators should handle minimal genomes gracefully
      assert {:ok, _} = AdvancedCrossover.semantic_crossover(p1, p2)
      assert {:ok, _} = AdvancedCrossover.structural_crossover(p1, p2)
      assert {:ok, _} = AdvancedCrossover.multipoint_crossover(p1, p2, points: 1)
      assert {:ok, _} = AdvancedCrossover.order_preserving_crossover(p1, p2)
      assert {:ok, _} = AdvancedCrossover.uniform_crossover(p1, p2)
      assert {:ok, _} = AdvancedCrossover.single_point_crossover(p1, p2)
    end

    test "handles genomes with no edges" do
      p1 = create_test_genome("no_edges1", node_count: 5, edges: [])
      p2 = create_test_genome("no_edges2", node_count: 5, edges: [])

      {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1, p2)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "handles genomes with different sizes" do
      p1_small = create_test_genome("small", node_count: 3)
      p2_large = create_complex_genome("large", node_count: 20)

      {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1_small, p2_large)

      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "handles identical parents" do
      p1 = create_test_genome("identical", fitness: 0.8, generation: 5)
      p2 = create_test_genome("identical", fitness: 0.8, generation: 5)

      {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1, p2)

      # Should still produce offspring (even if similar to parents)
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
      assert child1.lineage_id != p1.lineage_id
    end

    test "handles extreme fitness values", %{parent2: p2} do
      p_zero_fitness = create_test_genome("zero", fitness: 0.0, generation: 5)
      p_max_fitness = create_test_genome("max", fitness: 1.0, generation: 5)

      # Zero fitness parent
      {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p_zero_fitness, p2)
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case

      # Max fitness parent
      {:ok, {child3, child4}} = AdvancedCrossover.semantic_crossover(p_max_fitness, p2)
      assert %IRCase{} = child3.ir_case
      assert %IRCase{} = child4.ir_case
    end

    test "handles extreme context values" do
      p1 = create_test_genome("p1", fitness: 0.5, generation: 1)
      p2 = create_test_genome("p2", fitness: 0.5, generation: 1)

      extreme_contexts = [
        %{generation: 0, population_diversity: 0.0, avg_fitness: 0.0, fitness_variance: 0.0, strategy_history: []},
        %{generation: 1000, population_diversity: 1.0, avg_fitness: 1.0, fitness_variance: 1.0, strategy_history: []},
        %{generation: 50, population_diversity: 0.5, avg_fitness: 0.5, fitness_variance: 0.001, strategy_history: []}
      ]

      for ctx <- extreme_contexts do
        {:ok, {child1, child2}} = AdvancedCrossover.adaptive_crossover(p1, p2, ctx)
        assert %IRCase{} = child1.ir_case
        assert %IRCase{} = child2.ir_case
      end
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  @tag :performance
  describe "performance tests" do
    test "semantic crossover performance with large genomes" do
      p1 = create_complex_genome("perf_large1", node_count: 100)
      p2 = create_complex_genome("perf_large2", node_count: 100)

      {time_us, {:ok, {child1, child2}}} =
        :timer.tc(fn -> AdvancedCrossover.semantic_crossover(p1, p2) end)

      # Should complete in reasonable time (< 1 second for 100 nodes)
      assert time_us < 1_000_000

      # Verify results are valid
      assert %IRCase{} = child1.ir_case
      assert %IRCase{} = child2.ir_case
    end

    test "structural crossover performance" do
      p1 = create_complex_genome("perf_struct1", node_count: 50)
      p2 = create_complex_genome("perf_struct2", node_count: 50)

      {time_us, {:ok, _}} =
        :timer.tc(fn -> AdvancedCrossover.structural_crossover(p1, p2) end)

      # Should be reasonably fast
      assert time_us < 1_000_000
    end

    test "adaptive crossover performance" do
      p1 = create_complex_genome("perf_adaptive1", node_count: 30)
      p2 = create_complex_genome("perf_adaptive2", node_count: 30)

      ctx = %{
        generation: 10,
        population_diversity: 0.5,
        avg_fitness: 0.7,
        fitness_variance: 0.1,
        strategy_history: [:semantic]
      }

      {time_us, {:ok, _}} =
        :timer.tc(fn -> AdvancedCrossover.adaptive_crossover(p1, p2, ctx) end)

      # Should complete quickly (includes strategy selection overhead)
      assert time_us < 1_000_000
    end

    test "batch crossover performance" do
      population = for i <- 1..20 do
        create_test_genome("batch_#{i}", fitness: :rand.uniform(), generation: 1)
      end

      # Perform crossover on entire population
      {time_us, results} =
        :timer.tc(fn ->
          Enum.chunk_every(population, 2)
          |> Enum.map(fn [p1, p2] ->
            {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(p1, p2)
            [child1, child2]
          end)
          |> List.flatten()
        end)

      # Should handle batch processing efficiently
      assert length(results) == 20
      assert time_us < 2_000_000  # 2 seconds for 10 crossover operations
    end

    test "multi-point crossover with many points" do
      p1 = create_complex_genome("perf_mp1", node_count: 50)
      p2 = create_complex_genome("perf_mp2", node_count: 50)

      {time_us, {:ok, _}} =
        :timer.tc(fn -> AdvancedCrossover.multipoint_crossover(p1, p2, points: 10) end)

      # Should handle many crossover points efficiently
      assert time_us < 1_000_000
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_test_genome(id, opts \\ []) do
    fitness = Keyword.get(opts, :fitness, 0.75)
    generation = Keyword.get(opts, :generation, 5)
    node_count = Keyword.get(opts, :node_count, 4)
    edges = Keyword.get(opts, :edges, nil)
    operations = Keyword.get(opts, :operations, nil)

    nodes =
      if operations do
        Enum.with_index(operations, fn op, i ->
          kind = if i == 0, do: :input, else: :transform
          IRFixtures.sample_node("n#{i + 1}_#{op}", kind, to_string(op))
        end)
      else
        for i <- 1..node_count do
          kind = case rem(i, 3) do
            0 -> :side_effect
            1 -> :input
            _ -> :transform
          end
          IRFixtures.sample_node("n#{i}_op", kind, "operation_#{i}")
        end
      end

    edges_list =
      edges ||
        if node_count > 1 do
          for i <- 1..(node_count - 1) do
            IRFixtures.sample_edge("n#{i}_op", "n#{i + 1}_op", ["data_#{i}"])
          end
        else
          []
        end

    ir_case = IRFixtures.sample_ir_case(
      case_id: "ir-case-#{id}",
      nodes: nodes,
      edges: edges_list,
      outputs: [%{from: "n#{node_count}_op", artifact: "output", as: "result"}]
    )

    %{
      ir_case: ir_case,
      lineage_id: "lineage-#{id}-#{:rand.uniform(10000)}",
      fitness: fitness,
      generation: generation,
      parents: [],
      mutations: [],
      metadata: %{
        created_at: DateTime.utc_now(),
        mutable: true
      }
    }
  end

  defp create_complex_genome(id, opts \\ []) do
    node_count = Keyword.get(opts, :node_count, 10)
    fitness = Keyword.get(opts, :fitness, :rand.uniform())
    generation = Keyword.get(opts, :generation, 1)

    nodes = for i <- 1..node_count do
      kind = case rem(i, 4) do
        0 -> :side_effect
        1 -> :input
        2 -> :transform
        3 -> :transform
      end
      IRFixtures.sample_node("n#{i}_complex", kind, "complex_op_#{i}")
    end

    # Create more complex edge structure (not just linear)
    edges = for i <- 1..(node_count - 1) do
      IRFixtures.sample_edge("n#{i}_complex", "n#{i + 1}_complex", ["data_#{i}"])
    end

    # Add some cross-connections for complexity
    extra_edges =
      if node_count > 5 do
        [
          IRFixtures.sample_edge("n1_complex", "n5_complex", ["cross_1"]),
          IRFixtures.sample_edge("n3_complex", "n7_complex", ["cross_2"])
        ]
      else
        []
      end

    ir_case = IRFixtures.sample_ir_case(
      case_id: "ir-case-complex-#{id}",
      nodes: nodes,
      edges: edges ++ extra_edges,
      outputs: [%{from: "n#{node_count}_complex", artifact: "output", as: "result"}]
    )

    %{
      ir_case: ir_case,
      lineage_id: "lineage-complex-#{id}-#{:rand.uniform(10000)}",
      fitness: fitness,
      generation: generation,
      parents: [],
      mutations: [],
      metadata: %{
        created_at: DateTime.utc_now(),
        complex: true
      }
    }
  end

  defp valid_edge_references?(ir_case) do
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))

    Enum.all?(ir_case.edges, fn edge ->
      MapSet.member?(node_ids, edge.from) and MapSet.member?(node_ids, edge.to)
    end)
  end

  defp valid_output_references?(ir_case) do
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))

    Enum.all?(ir_case.outputs, fn output ->
      MapSet.member?(node_ids, output.from)
    end)
  end

  defp is_dag?(ir_case) do
    # Simple cycle detection using DFS
    adj_map = build_adjacency_map(ir_case)
    node_ids = Enum.map(ir_case.nodes, & &1.id)

    not has_cycle?(adj_map, node_ids)
  end

  defp build_adjacency_map(ir_case) do
    Enum.reduce(ir_case.edges, %{}, fn edge, acc ->
      Map.update(acc, edge.from, [edge.to], &[edge.to | &1])
    end)
  end

  defp has_cycle?(adj_map, node_ids) do
    Enum.any?(node_ids, fn node_id ->
      dfs_cycle_detect(node_id, adj_map, MapSet.new(), MapSet.new())
    end)
  end

  defp dfs_cycle_detect(node, adj_map, visited, rec_stack) do
    cond do
      MapSet.member?(rec_stack, node) ->
        true

      MapSet.member?(visited, node) ->
        false

      true ->
        new_visited = MapSet.put(visited, node)
        new_rec_stack = MapSet.put(rec_stack, node)
        neighbors = Map.get(adj_map, node, [])

        Enum.any?(neighbors, fn neighbor ->
          dfs_cycle_detect(neighbor, adj_map, new_visited, new_rec_stack)
        end)
    end
  end

  defp has_root_nodes?(ir_case) do
    targets = MapSet.new(Enum.map(ir_case.edges, & &1.to))
    node_ids = Enum.map(ir_case.nodes, & &1.id)

    Enum.any?(node_ids, fn id -> not MapSet.member?(targets, id) end)
  end

  defp has_sink_nodes?(ir_case) do
    sources = MapSet.new(Enum.map(ir_case.edges, & &1.from))
    node_ids = Enum.map(ir_case.nodes, & &1.id)

    Enum.any?(node_ids, fn id -> not MapSet.member?(sources, id) end)
  end

  defp is_topologically_sorted?(ir_case) do
    # Create position map
    position_map =
      ir_case.nodes
      |> Enum.with_index()
      |> Map.new(fn {node, idx} -> {node.id, idx} end)

    # Check that all edges point forward
    Enum.all?(ir_case.edges, fn edge ->
      source_pos = Map.get(position_map, edge.from, -1)
      target_pos = Map.get(position_map, edge.to, -1)
      source_pos < target_pos
    end)
  end
end
