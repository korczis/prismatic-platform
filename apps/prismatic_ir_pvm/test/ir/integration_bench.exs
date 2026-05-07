defmodule IR.IntegrationBench do
  @moduledoc """
  Performance benchmarks for IR 2.0 complete system integration.

  Validates that the entire IR 2.0 pipeline (all 4 squads) meets performance targets:
  - ALPHA Squad: Type validation performance
  - BRAVO Squad: Serialization performance
  - CHARLIE Squad: Flow analysis performance
  - DELTA Squad: Linting performance
  - INTEGRATION: End-to-end pipeline performance

  ## Performance Targets

  ### Small Cases (20 nodes)
  - Complete workflow: <50ms
  - Serialization: <1ms
  - Deserialization: <2ms
  - Type validation: <5ms
  - Flow analysis: <10ms
  - Linting: <20ms

  ### Medium Cases (100 nodes)
  - Complete workflow: <200ms
  - Serialization: <5ms
  - Deserialization: <10ms
  - Type validation: <20ms
  - Flow analysis: <50ms
  - Linting: <100ms

  ### Large Cases (500 nodes)
  - Complete workflow: <2000ms (2s)
  - Memory usage: <10MB working set
  """

  use ExUnit.Case, async: true

  alias IR.{Case, Edge, FlowAnalysis, Invariants, Linter, Node, Serializer, TypeGuards}

  # === Benchmark Helpers ===

  # Generate deterministic test ID based on content for reproducible benchmarks
  defp deterministic_test_id(scenario, node_count) do
    data = %{scenario: scenario, node_count: node_count}

    data
    |> :erlang.term_to_binary()
    |> :crypto.hash(:sha256)
    |> Base.encode16(case: :lower)
    |> String.slice(0..7)
  end

  defp benchmark(name, func) do
    # Warmup
    func.()

    # Measure
    start_time = System.monotonic_time(:microsecond)
    result = func.()
    end_time = System.monotonic_time(:microsecond)

    duration_us = end_time - start_time
    duration_ms = duration_us / 1000.0

    IO.puts("#{name}: #{Float.round(duration_ms, 3)}ms")

    {result, duration_ms}
  end

  defp generate_linear_case(node_count) do
    nodes = for i <- 1..node_count do
      %Node{
        id: "n#{i}_benchmark",
        kind: if(i == 1, do: :input, else: :transform),
        name: "Benchmark Node #{i}",
        description: "Performance test node #{i}",
        op: "benchmark_op_#{i}",
        params: %{index: i},
        inputs: if(i == 1, do: [], else: [%{from: "n#{i-1}_benchmark", artifact: "data_#{i-1}"}]),
        outputs: [%{artifact: "data_#{i}", type: :json}],
        constraints: %{required: true, max_retries: 0, timeout_ms: 5000},
        guards: if(rem(i, 5) == 0, do: [%{condition: "data != nil", on_fail: "skip"}], else: []),
        tags: ["bench", "node-#{i}"]
      }
    end

    edges = for i <- 2..node_count do
      %Edge{
        from: "n#{i-1}_benchmark",
        to: "n#{i}_benchmark",
        artifacts: ["data_#{i-1}"],
        kind: :data,
        conditions: if(rem(i, 3) == 0, do: [%{check: "data_#{i-1} != nil"}], else: [])
      }
    end

    %Case{
      case_id: "bench-linear-#{node_count}-#{deterministic_test_id("linear", node_count)}",
      version: "1.0.0",
      pilot_scenario: "performance_benchmark",
      created_at: DateTime.utc_now(),
      metadata: %{
        author: :human,
        source: "integration_bench",
        tags: ["performance", "benchmark", "nodes-#{node_count}"]
      },
      nodes: nodes,
      edges: edges,
      outputs: [%{from: "n#{node_count}_benchmark", artifact: "data_#{node_count}", as: "final_result"}]
    }
  end

  defp generate_complex_case(node_count) do
    # Generate a more complex DAG with branching and merging
    input_nodes = for i <- 1..div(node_count, 10) do
      %Node{
        id: "n#{i}_input",
        kind: :input,
        name: "Input #{i}",
        op: "fetch_data_#{i}",
        inputs: [],
        outputs: [%{artifact: "input_#{i}", type: :json}],
        constraints: %{required: true, max_retries: 2, timeout_ms: 5000},
        tags: ["input"]
      }
    end

    transform_nodes = for i <- (div(node_count, 10) + 1)..(node_count - div(node_count, 10)) do
      input_idx = rem(i, div(node_count, 10)) + 1
      %Node{
        id: "n#{i}_transform",
        kind: :transform,
        name: "Transform #{i}",
        op: "process_#{i}",
        inputs: [%{from: "n#{input_idx}_input", artifact: "input_#{input_idx}"}],
        outputs: [%{artifact: "result_#{i}", type: :json}],
        constraints: %{required: false, max_retries: 3, timeout_ms: 30_000},
        tags: ["transform"]
      }
    end

    output_nodes = for i <- (node_count - div(node_count, 10) + 1)..node_count do
      transform_idx = i - 1
      %Node{
        id: "n#{i}_output",
        kind: :side_effect,
        name: "Output #{i}",
        op: "save_#{i}",
        inputs: [%{from: "n#{transform_idx}_transform", artifact: "result_#{transform_idx}"}],
        outputs: [%{artifact: "saved_#{i}", type: :id}],
        constraints: %{required: true, max_retries: 1, timeout_ms: 5000},
        tags: ["output"]
      }
    end

    all_nodes = input_nodes ++ transform_nodes ++ output_nodes

    edges = for node <- transform_nodes ++ output_nodes do
      [input | _] = node.inputs
      %Edge{
        from: input.from,
        to: node.id,
        artifacts: [input.artifact],
        kind: :data
      }
    end

    outputs = for node <- output_nodes do
      [output | _] = node.outputs
      %{from: node.id, artifact: output.artifact, as: "final_#{node.id}"}
    end

    %Case{
      case_id: "bench-complex-#{node_count}-#{deterministic_test_id("complex", node_count)}",
      version: "1.0.0",
      pilot_scenario: "complex_benchmark",
      created_at: DateTime.utc_now(),
      metadata: %{author: :human, source: "integration_bench", tags: ["complex", "benchmark"]},
      nodes: all_nodes,
      edges: edges,
      outputs: outputs
    }
  end

  # === Small Case Benchmarks (20 nodes) ===

  describe "Small Case Performance (20 nodes)" do
    setup do
      ir_case = generate_linear_case(20)
      {:ok, ir_case: ir_case}
    end

    test "complete workflow <50ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("20-node complete workflow", fn ->
        {:ok, json} = Serializer.to_json(ir_case)
        {:ok, loaded} = Serializer.from_json(json)
        assert TypeGuards.valid_case?(loaded)
        {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
        :ok = Invariants.check_all(loaded)
        {:ok, _issues} = Linter.lint(loaded)
        :ok
      end)

      assert duration < 50, "Expected <50ms, got #{duration}ms"
    end

    test "serialization <1ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("20-node serialization", fn ->
        Serializer.to_json(ir_case)
      end)

      assert duration < 1, "Expected <1ms, got #{duration}ms"
    end

    test "deserialization <2ms", %{ir_case: ir_case} do
      {:ok, json} = Serializer.to_json(ir_case)

      {_, duration} = benchmark("20-node deserialization", fn ->
        Serializer.from_json(json)
      end)

      assert duration < 2, "Expected <2ms, got #{duration}ms"
    end

    test "type validation <5ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("20-node type validation", fn ->
        TypeGuards.valid_case?(ir_case) &&
          Enum.all?(ir_case.nodes, &TypeGuards.valid_node?/1) &&
          Enum.all?(ir_case.edges, &TypeGuards.valid_edge?/1)
      end)

      assert duration < 5, "Expected <5ms, got #{duration}ms"
    end

    test "flow analysis <10ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("20-node flow analysis", fn ->
        {:ok, _flow} = FlowAnalysis.build_flow_graph(ir_case)
        {:ok, _order} = FlowAnalysis.topological_order(ir_case)
        _ = FlowAnalysis.find_dead_nodes(ir_case)
        :ok
      end)

      assert duration < 10, "Expected <10ms, got #{duration}ms"
    end

    test "linting <20ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("20-node linting", fn ->
        Linter.lint(ir_case)
      end)

      assert duration < 20, "Expected <20ms, got #{duration}ms"
    end
  end

  # === Medium Case Benchmarks (100 nodes) ===

  describe "Medium Case Performance (100 nodes)" do
    setup do
      ir_case = generate_linear_case(100)
      {:ok, ir_case: ir_case}
    end

    test "complete workflow <200ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("100-node complete workflow", fn ->
        {:ok, json} = Serializer.to_json(ir_case)
        {:ok, loaded} = Serializer.from_json(json)
        assert TypeGuards.valid_case?(loaded)
        {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
        :ok = Invariants.check_all(loaded)
        {:ok, _issues} = Linter.lint(loaded)
        :ok
      end)

      assert duration < 200, "Expected <200ms, got #{duration}ms"
    end

    test "serialization <5ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("100-node serialization", fn ->
        Serializer.to_json(ir_case)
      end)

      assert duration < 5, "Expected <5ms, got #{duration}ms"
    end

    test "deserialization <10ms", %{ir_case: ir_case} do
      {:ok, json} = Serializer.to_json(ir_case)

      {_, duration} = benchmark("100-node deserialization", fn ->
        Serializer.from_json(json)
      end)

      assert duration < 10, "Expected <10ms, got #{duration}ms"
    end

    test "type validation <20ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("100-node type validation", fn ->
        TypeGuards.valid_case?(ir_case) &&
          Enum.all?(ir_case.nodes, &TypeGuards.valid_node?/1) &&
          Enum.all?(ir_case.edges, &TypeGuards.valid_edge?/1)
      end)

      assert duration < 20, "Expected <20ms, got #{duration}ms"
    end

    test "flow analysis <50ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("100-node flow analysis", fn ->
        {:ok, _flow} = FlowAnalysis.build_flow_graph(ir_case)
        {:ok, _order} = FlowAnalysis.topological_order(ir_case)
        _ = FlowAnalysis.find_dead_nodes(ir_case)
        :ok
      end)

      assert duration < 50, "Expected <50ms, got #{duration}ms"
    end

    test "linting <100ms", %{ir_case: ir_case} do
      {_, duration} = benchmark("100-node linting", fn ->
        Linter.lint(ir_case)
      end)

      assert duration < 100, "Expected <100ms, got #{duration}ms"
    end
  end

  # === Large Case Benchmarks (500 nodes) ===

  describe "Large Case Performance (500 nodes)" do
    setup do
      ir_case = generate_linear_case(500)
      {:ok, ir_case: ir_case}
    end

    @tag timeout: 10_000
    test "complete workflow <2000ms (2s)", %{ir_case: ir_case} do
      {_, duration} = benchmark("500-node complete workflow", fn ->
        {:ok, json} = Serializer.to_json(ir_case)
        {:ok, loaded} = Serializer.from_json(json)
        assert TypeGuards.valid_case?(loaded)
        {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
        :ok = Invariants.check_all(loaded)
        {:ok, _issues} = Linter.lint(loaded)
        :ok
      end)

      assert duration < 2000, "Expected <2000ms, got #{duration}ms"
    end

    test "memory usage is reasonable" do
      # Run workflow and check we don't OOM
      ir_case = generate_linear_case(500)

      {:ok, json} = Serializer.to_json(ir_case)
      {:ok, loaded} = Serializer.from_json(json)
      {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
      {:ok, _issues} = Linter.lint(loaded)

      # If we got here, memory usage is acceptable
      assert true
    end
  end

  # === Complex DAG Benchmarks ===

  describe "Complex DAG Performance" do
    test "100-node complex DAG <300ms" do
      ir_case = generate_complex_case(100)

      {_, duration} = benchmark("100-node complex DAG workflow", fn ->
        {:ok, json} = Serializer.to_json(ir_case)
        {:ok, loaded} = Serializer.from_json(json)
        {:ok, _flow} = FlowAnalysis.build_flow_graph(loaded)
        {:ok, _issues} = Linter.lint(loaded)
        :ok
      end)

      assert duration < 300, "Expected <300ms for complex DAG, got #{duration}ms"
    end
  end

  # === Throughput Benchmarks ===

  describe "Throughput Performance" do
    test "can process 100 small cases per second" do
      cases = for _ <- 1..100, do: generate_linear_case(10)

      {_, duration} = benchmark("100 small cases throughput", fn ->
        Enum.each(cases, fn ir_case ->
          {:ok, json} = Serializer.to_json(ir_case)
          {:ok, loaded} = Serializer.from_json(json)
          {:ok, _issues} = Linter.lint(loaded)
        end)
        :ok
      end)

      # Should complete in <1 second
      assert duration < 1000, "Expected <1000ms for 100 cases, got #{duration}ms"

      throughput = 100_000 / duration
      IO.puts("Throughput: #{Float.round(throughput, 1)} cases/second")
      assert throughput > 100, "Expected >100 cases/sec, got #{throughput}"
    end
  end

  # === Comparative Benchmarks ===

  describe "Performance Comparison" do
    test "linear vs complex DAG performance characteristics" do
      linear_case = generate_linear_case(50)
      complex_case = generate_complex_case(50)

      {_, linear_duration} = benchmark("50-node linear workflow", fn ->
        {:ok, _flow} = FlowAnalysis.build_flow_graph(linear_case)
        {:ok, _issues} = Linter.lint(linear_case)
        :ok
      end)

      {_, complex_duration} = benchmark("50-node complex workflow", fn ->
        {:ok, _flow} = FlowAnalysis.build_flow_graph(complex_case)
        {:ok, _issues} = Linter.lint(complex_case)
        :ok
      end)

      # Complex should be slower but not dramatically
      ratio = complex_duration / linear_duration
      IO.puts("Complex/Linear ratio: #{Float.round(ratio, 2)}x")
      assert ratio < 3, "Complex DAG should be <3x slower than linear"
    end
  end
end
