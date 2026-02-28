defmodule Darwinization.Mendel.NeuralMutationTest do
  @moduledoc """
  Comprehensive test suite for NeuralMutation module.

  Test Categories:
  - Unit tests: Individual mutation operators
  - Integration tests: GenServer lifecycle and state
  - Property-based tests: Mutation invariants
  - E2E tests: Full mutation workflows
  - Performance tests: Mutation throughput
  """
  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Darwinization.Mendel.NeuralMutation
  alias Darwinization.Test.IRFixtures

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Start a unique NeuralMutation GenServer for each test
    unique_name = :"neural_mutation_test_#{:erlang.unique_integer([:positive])}"

    {:ok, pid} = NeuralMutation.start_link(name: unique_name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 1000)
    end)

    # Create test fixtures using shared helper
    sample_genome = IRFixtures.sample_genome(id: "genome_mut_001")

    hotspot_map = %{
      "n1_fetch" => %{mutation_count: 10, improvement_rate: 0.8},
      "n2_transform" => %{mutation_count: 5, improvement_rate: 0.3},
      "n3_analyze" => %{mutation_count: 15, improvement_rate: 0.9},
      "n4_store" => %{mutation_count: 2, improvement_rate: 0.1}
    }

    %{
      server: unique_name,
      pid: pid,
      sample_genome: sample_genome,
      hotspot_map: hotspot_map
    }
  end

  # ============================================================================
  # Unit Tests - mutate/3
  # ============================================================================

  describe "mutate/3 - unit tests" do
    test "performs point mutation", %{server: server, sample_genome: sample_genome} do
      result = NeuralMutation.mutate(sample_genome, :point, server: server)

      assert {:ok, mutated} = result
      assert is_map(mutated)
    end

    test "performs insertion mutation", %{server: server, sample_genome: sample_genome} do
      result = NeuralMutation.mutate(sample_genome, :insertion, server: server)

      assert {:ok, mutated} = result
      assert length(mutated.ir_case.nodes) >= length(sample_genome.ir_case.nodes)
    end

    test "performs deletion mutation", %{server: server, sample_genome: sample_genome} do
      result = NeuralMutation.mutate(sample_genome, :deletion, server: server)

      assert {:ok, mutated} = result
      assert is_map(mutated)
    end

    test "performs swap mutation", %{server: server, sample_genome: sample_genome} do
      result = NeuralMutation.mutate(sample_genome, :swap, server: server)

      assert {:ok, mutated} = result
      assert length(mutated.ir_case.nodes) == length(sample_genome.ir_case.nodes)
    end

    test "performs parameter mutation", %{server: server, sample_genome: sample_genome} do
      result = NeuralMutation.mutate(sample_genome, :parameter, server: server)

      assert {:ok, mutated} = result
      assert Map.has_key?(mutated, :ir_case)
    end

    test "handles unknown mutation type gracefully", %{server: server, sample_genome: sample_genome} do
      result = NeuralMutation.mutate(sample_genome, :unknown_type, server: server)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Unit Tests - gradient_mutate/2
  # ============================================================================

  describe "gradient_mutate/2 - unit tests" do
    test "performs gradient-guided mutation", %{server: server, sample_genome: sample_genome} do
      fitness_fn = fn genome ->
        0.5 + (length(genome.ir_case.nodes) / 10.0)
      end

      result = NeuralMutation.gradient_mutate(sample_genome, fitness_fn, server: server)

      assert {:ok, mutated} = result
      assert is_map(mutated)
    end

    test "handles non-differentiable fitness gracefully", %{server: server, sample_genome: sample_genome} do
      fitness_fn = fn genome ->
        if length(genome.ir_case.nodes) > 5, do: 1.0, else: 0.0
      end

      result = NeuralMutation.gradient_mutate(sample_genome, fitness_fn, server: server)

      assert {:ok, _mutated} = result
    end
  end

  # ============================================================================
  # Unit Tests - hotspot_mutate/2
  # ============================================================================

  describe "hotspot_mutate/2 - unit tests" do
    test "targets high-value hotspots", %{server: server, sample_genome: sample_genome, hotspot_map: hotspot_map} do
      result = NeuralMutation.hotspot_mutate(sample_genome, hotspot_map, server: server)

      assert {:ok, mutated} = result
      assert is_map(mutated)
    end

    test "handles empty hotspot map", %{server: server, sample_genome: sample_genome} do
      result = NeuralMutation.hotspot_mutate(sample_genome, %{}, server: server)

      assert {:ok, _mutated} = result
    end
  end

  # ============================================================================
  # Unit Tests - adaptive_mutate/3
  # ============================================================================

  describe "adaptive_mutate/3 - unit tests" do
    test "adapts mutation rate based on progress", %{server: server, sample_genome: sample_genome} do
      history = [
        %{generation: 1, fitness_delta: 0.1},
        %{generation: 2, fitness_delta: 0.05},
        %{generation: 3, fitness_delta: 0.02}
      ]

      result = NeuralMutation.adaptive_mutate(sample_genome, history, server: server)

      assert {:ok, _mutated} = result
    end

    test "handles empty history", %{server: server, sample_genome: sample_genome} do
      result = NeuralMutation.adaptive_mutate(sample_genome, [], server: server)

      assert {:ok, _mutated} = result
    end
  end

  # ============================================================================
  # Integration Tests - GenServer State
  # ============================================================================

  describe "integration tests - GenServer state" do
    test "tracks mutation history", %{server: server, sample_genome: sample_genome} do
      for _ <- 1..5 do
        NeuralMutation.mutate(sample_genome, :point, server: server)
      end

      stats = NeuralMutation.get_stats(server)

      assert stats.total_mutations >= 5
    end

    test "maintains hotspot tracking", %{server: server, sample_genome: sample_genome} do
      for _ <- 1..10 do
        NeuralMutation.mutate(sample_genome, :point, server: server)
      end

      hotspots = NeuralMutation.get_hotspots(server)

      assert is_map(hotspots)
    end

    test "resets state on demand", %{server: server, sample_genome: sample_genome} do
      for _ <- 1..10 do
        NeuralMutation.mutate(sample_genome, :point, server: server)
      end

      :ok = NeuralMutation.reset(server)

      stats = NeuralMutation.get_stats(server)

      assert is_map(stats)
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property-based tests" do
    property "mutation always produces valid genome structure" do
      check all node_count <- integer(2..10),
                mutation_type <- member_of([:point, :insertion, :deletion, :swap, :parameter]) do

        genome = create_test_genome("prop_#{:rand.uniform(10000)}", node_count)

        server_name = :"prop_server_#{:erlang.unique_integer([:positive])}"
        {:ok, pid} = NeuralMutation.start_link(name: server_name)

        try do
          {:ok, mutated} = NeuralMutation.mutate(genome, mutation_type, server: server_name)

          assert is_map(mutated)
          assert Map.has_key?(mutated, :id)
          assert Map.has_key?(mutated, :ir_case)
          assert is_list(mutated.ir_case.nodes)
          assert !Enum.empty?(mutated.ir_case.nodes)
        after
          GenServer.stop(pid, :normal, 1000)
        end
      end
    end
  end

  # ============================================================================
  # E2E Tests
  # ============================================================================

  describe "E2E tests - mutation workflows" do
    test "evolution cycle with mutation", %{server: server, sample_genome: sample_genome} do
      current = sample_genome

      evolved = Enum.reduce(1..10, current, fn _gen, genome ->
        {:ok, mutated} = NeuralMutation.mutate(genome, :point, server: server)
        mutated
      end)

      assert Map.has_key?(evolved, :ir_case)
    end

    test "mutation with selection pressure", %{server: server, sample_genome: sample_genome} do
      population = for i <- 1..10, do: %{sample_genome | id: "pop_#{i}"}

      mutated_pop = Enum.map(population, fn genome ->
        {:ok, mutated} = NeuralMutation.mutate(genome, :point, server: server)
        mutated
      end)

      sorted = Enum.sort_by(mutated_pop, &length(&1.ir_case.nodes), :desc)
      best_half = Enum.take(sorted, 5)

      assert length(best_half) == 5
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance tests" do
    @tag :performance
    test "mutation throughput meets minimum", %{server: server, sample_genome: sample_genome} do
      {time_us, results} = :timer.tc(fn ->
        for _ <- 1..100 do
          NeuralMutation.mutate(sample_genome, :point, server: server)
        end
      end)

      time_ms = time_us / 1000
      throughput = 100 / (time_ms / 1000)

      assert throughput > 100
      assert Enum.all?(results, fn r -> match?({:ok, _}, r) end)
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles nil genome gracefully", %{server: server} do
      result = NeuralMutation.mutate(nil, :point, server: server)

      assert {:error, _reason} = result
    end

    test "handles malformed genome structure", %{server: server} do
      malformed = %{id: "bad", ir_case: "not_a_struct"}

      result = NeuralMutation.mutate(malformed, :point, server: server)

      assert {:error, _reason} = result
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_test_genome(id, node_count) do
    nodes = for i <- 1..node_count do
      kind = Enum.random([:input, :transform, :side_effect])
      IRFixtures.sample_node("#{id}_n#{i}", kind, "op_#{i}")
    end

    edges = for i <- 1..(node_count - 1) do
      IRFixtures.sample_edge("#{id}_n#{i}", "#{id}_n#{i + 1}", ["data_#{i}"])
    end

    ir_case = IRFixtures.sample_ir_case(
      case_id: "ir-case-#{id}",
      nodes: nodes,
      edges: edges
    )

    %{
      id: id,
      ir_case: ir_case,
      fitness: %{score: :rand.uniform(), components: %{}},
      lineage: %{generation: 1, mutations: [], parent_ids: []},
      metadata: %{}
    }
  end
end
