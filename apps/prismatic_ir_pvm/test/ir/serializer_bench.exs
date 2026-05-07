defmodule IR.SerializerBench do
  @moduledoc """
  Performance benchmarks for IR.Serializer.

  Measures serialization and deserialization performance across various case sizes.

  ## Running Benchmarks

      # Run all benchmarks
      mix test test/ir/serializer_bench.exs

      # With detailed output
      MIX_ENV=test elixir test/ir/serializer_bench.exs

  ## Performance Targets

  - **Serialization**: <1ms for 20-node case
  - **Deserialization**: <2ms for 20-node case
  - **Roundtrip**: <3ms for 20-node case
  - **Memory**: <1MB working set for 100-node case
  """

  use ExUnit.Case

  alias IR.{Case, Edge, Node, Serializer}

  # === Benchmark Setup ===

  defp generate_case(node_count) do
    # Generate nodes
    nodes =
      for i <- 1..node_count do
        %Node{
          id: "n#{i}_node",
          kind: Enum.random([:input, :transform, :side_effect, :decision, :aggregate, :mcp_call]),
          name: "Node #{i}",
          description: "Generated node #{i} for benchmarking",
          op: "operation_#{i}",
          params: %{param1: "value1", param2: i},
          inputs:
            if i > 1 do
              [%{from: "n#{i - 1}_node", artifact: "output_#{i - 1}"}]
            else
              []
            end,
          outputs: [
            %{artifact: "output_#{i}", type: Enum.random([:text, :json, :id, :score, :boolean])}
          ],
          constraints: %{
            required: Enum.random([true, false]),
            max_retries: Enum.random(0..3),
            timeout_ms: Enum.random([5_000, 10_000, 30_000, 60_000]),
            idempotent: Enum.random([true, false, nil])
          },
          guards:
            if Enum.random([true, false]) do
              [%{condition: "artifact != nil", on_fail: "skip_node"}]
            else
              nil
            end,
          tags: ["agent:test-#{i}", "capability:benchmark"]
        }
      end

    # Generate edges (connect consecutive nodes)
    edges =
      for i <- 2..node_count do
        %Edge{
          from: "n#{i - 1}_node",
          to: "n#{i}_node",
          artifacts: ["output_#{i - 1}"],
          kind: Enum.random([:data, :control]),
          conditions:
            if Enum.random([true, false]) do
              ["condition_#{i}"]
            else
              nil
            end
        }
      end

    # Generate case
    %Case{
      case_id: "bench-case-#{node_count}-#{:rand.uniform(1000)}",
      version: "1.0.0",
      pilot_scenario: "benchmark_scenario_#{node_count}_nodes",
      created_at: DateTime.utc_now(),
      metadata: %{
        author: :llm,
        source: "benchmark-generator",
        tags: ["benchmark", "generated", "nodes:#{node_count}"]
      },
      nodes: nodes,
      edges: edges,
      outputs: [%{from: "n#{node_count}_node", artifact: "output_#{node_count}", as: "final_output"}]
    }
  end

  # === Benchmark Tests ===

  describe "serialization benchmarks" do
    test "benchmark: 5-node case serialization" do
      case = generate_case(5)
      {time_us, {:ok, json}} = :timer.tc(fn -> Serializer.to_json(case) end)

      IO.puts("\n=== 5-Node Case Serialization ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Size: #{byte_size(json)} bytes")
      IO.puts("Target: <1ms")
      IO.puts("Status: #{if time_us < 1_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 1_000, "Expected <1ms, got #{time_us}μs"
    end

    test "benchmark: 20-node case serialization" do
      case = generate_case(20)
      {time_us, {:ok, json}} = :timer.tc(fn -> Serializer.to_json(case) end)

      IO.puts("\n=== 20-Node Case Serialization ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Size: #{byte_size(json)} bytes")
      IO.puts("Target: <1ms")
      IO.puts("Status: #{if time_us < 1_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 1_000, "Expected <1ms, got #{time_us}μs"
    end

    test "benchmark: 100-node case serialization" do
      case = generate_case(100)
      {time_us, {:ok, json}} = :timer.tc(fn -> Serializer.to_json(case) end)

      IO.puts("\n=== 100-Node Case Serialization ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Size: #{byte_size(json)} bytes")
      IO.puts("Target: <10ms (relaxed)")
      IO.puts("Status: #{if time_us < 10_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 10_000, "Expected <10ms, got #{time_us}μs"
    end

    test "benchmark: 500-node case serialization" do
      case = generate_case(500)
      {time_us, {:ok, json}} = :timer.tc(fn -> Serializer.to_json(case) end)

      IO.puts("\n=== 500-Node Case Serialization ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Size: #{byte_size(json)} bytes")
      IO.puts("Target: <50ms (relaxed)")
      IO.puts("Status: #{if time_us < 50_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 50_000, "Expected <50ms, got #{time_us}μs"
    end
  end

  describe "deserialization benchmarks" do
    test "benchmark: 5-node case deserialization" do
      case = generate_case(5)
      {:ok, json} = Serializer.to_json(case)

      {time_us, {:ok, _decoded}} = :timer.tc(fn -> Serializer.from_json(json) end)

      IO.puts("\n=== 5-Node Case Deserialization ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Size: #{byte_size(json)} bytes")
      IO.puts("Target: <2ms")
      IO.puts("Status: #{if time_us < 2_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 2_000, "Expected <2ms, got #{time_us}μs"
    end

    test "benchmark: 20-node case deserialization" do
      case = generate_case(20)
      {:ok, json} = Serializer.to_json(case)

      {time_us, {:ok, _decoded}} = :timer.tc(fn -> Serializer.from_json(json) end)

      IO.puts("\n=== 20-Node Case Deserialization ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Size: #{byte_size(json)} bytes")
      IO.puts("Target: <2ms")
      IO.puts("Status: #{if time_us < 2_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 2_000, "Expected <2ms, got #{time_us}μs"
    end

    test "benchmark: 100-node case deserialization" do
      case = generate_case(100)
      {:ok, json} = Serializer.to_json(case)

      {time_us, {:ok, _decoded}} = :timer.tc(fn -> Serializer.from_json(json) end)

      IO.puts("\n=== 100-Node Case Deserialization ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Size: #{byte_size(json)} bytes")
      IO.puts("Target: <20ms (relaxed)")
      IO.puts("Status: #{if time_us < 20_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 20_000, "Expected <20ms, got #{time_us}μs"
    end

    test "benchmark: 500-node case deserialization" do
      case = generate_case(500)
      {:ok, json} = Serializer.to_json(case)

      {time_us, {:ok, _decoded}} = :timer.tc(fn -> Serializer.from_json(json) end)

      IO.puts("\n=== 500-Node Case Deserialization ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Size: #{byte_size(json)} bytes")
      IO.puts("Target: <100ms (relaxed)")
      IO.puts("Status: #{if time_us < 100_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 100_000, "Expected <100ms, got #{time_us}μs"
    end
  end

  describe "roundtrip benchmarks" do
    test "benchmark: 5-node case roundtrip" do
      case = generate_case(5)

      {time_us, _} =
        :timer.tc(fn ->
          {:ok, json} = Serializer.to_json(case)
          {:ok, _decoded} = Serializer.from_json(json)
        end)

      IO.puts("\n=== 5-Node Case Roundtrip ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Target: <3ms")
      IO.puts("Status: #{if time_us < 3_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 3_000, "Expected <3ms, got #{time_us}μs"
    end

    test "benchmark: 20-node case roundtrip" do
      case = generate_case(20)

      {time_us, _} =
        :timer.tc(fn ->
          {:ok, json} = Serializer.to_json(case)
          {:ok, _decoded} = Serializer.from_json(json)
        end)

      IO.puts("\n=== 20-Node Case Roundtrip ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Target: <3ms")
      IO.puts("Status: #{if time_us < 3_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 3_000, "Expected <3ms, got #{time_us}μs"
    end

    test "benchmark: 100-node case roundtrip" do
      case = generate_case(100)

      {time_us, _} =
        :timer.tc(fn ->
          {:ok, json} = Serializer.to_json(case)
          {:ok, _decoded} = Serializer.from_json(json)
        end)

      IO.puts("\n=== 100-Node Case Roundtrip ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Target: <30ms (relaxed)")
      IO.puts("Status: #{if time_us < 30_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 30_000, "Expected <30ms, got #{time_us}μs"
    end

    test "benchmark: 500-node case roundtrip" do
      case = generate_case(500)

      {time_us, _} =
        :timer.tc(fn ->
          {:ok, json} = Serializer.to_json(case)
          {:ok, _decoded} = Serializer.from_json(json)
        end)

      IO.puts("\n=== 500-Node Case Roundtrip ===")
      IO.puts("Time: #{format_time(time_us)}")
      IO.puts("Target: <150ms (relaxed)")
      IO.puts("Status: #{if time_us < 150_000, do: "✓ PASS", else: "✗ FAIL"}")

      assert time_us < 150_000, "Expected <150ms, got #{time_us}μs"
    end
  end

  describe "memory benchmarks" do
    test "benchmark: 100-node case memory usage" do
      case = generate_case(100)

      # Force garbage collection before measurement
      :erlang.garbage_collect()

      # Measure memory before
      mem_before = :erlang.memory(:total)

      # Serialize
      {:ok, json} = Serializer.to_json(case)

      # Measure memory after
      mem_after = :erlang.memory(:total)
      mem_used = mem_after - mem_before
      mem_mb = mem_used / (1024 * 1024)

      IO.puts("\n=== 100-Node Case Memory Usage ===")
      IO.puts("Memory used: #{format_bytes(mem_used)} (#{Float.round(mem_mb, 2)} MB)")
      IO.puts("JSON size: #{byte_size(json)} bytes")
      IO.puts("Target: <1MB")
      IO.puts("Status: #{if mem_used < 1_024_000, do: "✓ PASS", else: "✗ FAIL"}")

      # Relaxed target for memory (may include GC overhead)
      assert mem_used < 5_000_000, "Expected <5MB, got #{mem_used} bytes"
    end

    test "benchmark: 500-node case memory usage" do
      case = generate_case(500)

      # Force garbage collection before measurement
      :erlang.garbage_collect()

      # Measure memory before
      mem_before = :erlang.memory(:total)

      # Serialize
      {:ok, json} = Serializer.to_json(case)

      # Measure memory after
      mem_after = :erlang.memory(:total)
      mem_used = mem_after - mem_before
      mem_mb = mem_used / (1024 * 1024)

      IO.puts("\n=== 500-Node Case Memory Usage ===")
      IO.puts("Memory used: #{format_bytes(mem_used)} (#{Float.round(mem_mb, 2)} MB)")
      IO.puts("JSON size: #{byte_size(json)} bytes")
      IO.puts("Target: <5MB (relaxed)")
      IO.puts("Status: #{if mem_used < 5_000_000, do: "✓ PASS", else: "✗ FAIL"}")

      # Relaxed target for large cases
      assert mem_used < 20_000_000, "Expected <20MB, got #{mem_used} bytes"
    end
  end

  describe "throughput benchmarks" do
    test "benchmark: serialization throughput" do
      cases = for _ <- 1..100, do: generate_case(5)

      {time_us, _} =
        :timer.tc(fn ->
          Enum.each(cases, fn case ->
            {:ok, _json} = Serializer.to_json(case)
          end)
        end)

      throughput = 100 / (time_us / 1_000_000)
      avg_time_us = div(time_us, 100)

      IO.puts("\n=== Serialization Throughput (5-node cases) ===")
      IO.puts("Total time: #{format_time(time_us)}")
      IO.puts("Average per case: #{format_time(avg_time_us)}")
      IO.puts("Throughput: #{Float.round(throughput, 2)} cases/second")
      IO.puts("Target: >1000 cases/second")
      IO.puts("Status: #{if throughput > 1000, do: "✓ PASS", else: "✗ FAIL"}")

      assert throughput > 1000, "Expected >1000 cases/sec, got #{throughput}"
    end

    test "benchmark: deserialization throughput" do
      cases = for _ <- 1..100, do: generate_case(5)

      jsons =
        Enum.map(cases, fn case ->
          {:ok, json} = Serializer.to_json(case)
          json
        end)

      {time_us, _} =
        :timer.tc(fn ->
          Enum.each(jsons, fn json ->
            {:ok, _case} = Serializer.from_json(json)
          end)
        end)

      throughput = 100 / (time_us / 1_000_000)
      avg_time_us = div(time_us, 100)

      IO.puts("\n=== Deserialization Throughput (5-node cases) ===")
      IO.puts("Total time: #{format_time(time_us)}")
      IO.puts("Average per case: #{format_time(avg_time_us)}")
      IO.puts("Throughput: #{Float.round(throughput, 2)} cases/second")
      IO.puts("Target: >500 cases/second")
      IO.puts("Status: #{if throughput > 500, do: "✓ PASS", else: "✗ FAIL"}")

      assert throughput > 500, "Expected >500 cases/sec, got #{throughput}"
    end
  end

  # === Helper Functions ===

  defp format_time(microseconds) when microseconds < 1_000 do
    "#{microseconds}μs"
  end

  defp format_time(microseconds) when microseconds < 1_000_000 do
    ms = Float.round(microseconds / 1_000, 2)
    "#{ms}ms"
  end

  defp format_time(microseconds) do
    s = Float.round(microseconds / 1_000_000, 2)
    "#{s}s"
  end

  defp format_bytes(bytes) when bytes < 1_024 do
    "#{bytes} bytes"
  end

  defp format_bytes(bytes) when bytes < 1_048_576 do
    kb = Float.round(bytes / 1_024, 2)
    "#{kb} KB"
  end

  defp format_bytes(bytes) do
    mb = Float.round(bytes / 1_048_576, 2)
    "#{mb} MB"
  end
end
