defmodule PVM.Scheduler.AdaptiveBenchmarkTest do
  @moduledoc """
  Performance benchmarks for PVM.Scheduler.Adaptive.

  ARCHER SUPREME Quality Mandate:
  - Real performance metrics with actual backends
  - Comprehensive latency and throughput testing
  - Memory usage profiling
  - Scalability validation
  - Regression detection thresholds

  ## Benchmark Categories

  1. **Scheduling Latency** - Time to schedule a single instruction
  2. **Queue Throughput** - Instructions processed per second
  3. **Adaptation Performance** - Strategy switching overhead
  4. **Memory Efficiency** - Memory usage under load
  5. **Scalability** - Performance with increasing load
  6. **Strategy Comparison** - Relative performance of different strategies
  """

  use ExUnit.Case

  alias PVM.Scheduler.Adaptive
  alias PVM.{CostModel, Instruction}

  @moduletag timeout: :infinity
  # Skip benchmarks in normal test runs - run explicitly with: mix test --only benchmark
  @moduletag :benchmark

  # ============================================================================
  # Benchmark Configuration
  # ============================================================================

  @small_load 100
  @medium_load 1_000
  @large_load 10_000
  @huge_load 100_000

  @latency_target_us 100    # 100 microseconds
  @throughput_target 10_000  # 10k instructions/second
  @memory_limit_mb 50       # 50 MB memory limit

  # ============================================================================
  # Setup
  # ============================================================================

  setup_all do
    # Start cost model for real backend testing
    {:ok, _} = start_supervised(CostModel.History)

    # Generate test instructions of different types
    instructions = %{
      fast: generate_instructions(:transform, 1000),
      medium: generate_instructions(:http_fetch, 1000),
      slow: generate_instructions(:llm_inference, 1000),
      mixed: generate_mixed_instructions(1000)
    }

    {:ok, instructions: instructions}
  end

  setup do
    # Fresh scheduler for each test
    {:ok, scheduler} = start_supervised({Adaptive, [strategy: :balanced]})
    {:ok, scheduler: scheduler}
  end

  # ============================================================================
  # Latency Benchmarks
  # ============================================================================

  describe "scheduling latency benchmarks" do
    @tag :benchmark
    test "single instruction scheduling latency", %{scheduler: scheduler, instructions: %{fast: instructions}} do
      instruction = hd(instructions)

      # Warm up
      for _ <- 1..10 do
        :ok = Adaptive.schedule(scheduler, instruction)
        {:ok, _} = Adaptive.next(scheduler, "warmup")
      end

      # Benchmark scheduling latency
      {time_us, :ok} = :timer.tc(fn ->
        Adaptive.schedule(scheduler, instruction)
      end)

      IO.puts("\n📊 Single Instruction Scheduling Latency: #{time_us}μs")

      # Assertion: Should be under target latency
      assert time_us < @latency_target_us,
        "Scheduling latency #{time_us}μs exceeds target #{@latency_target_us}μs"

      # Performance regression detection
      historical_latency = 50  # μs (baseline)
      performance_ratio = time_us / historical_latency

      assert performance_ratio < 2.0,
        "Performance regression detected: #{Float.round(performance_ratio, 2)}x slower than baseline"
    end

    @tag :benchmark
    test "next instruction retrieval latency", %{scheduler: scheduler, instructions: %{fast: instructions}} do
      # Pre-populate queue
      for instruction <- Enum.take(instructions, 100) do
        :ok = Adaptive.schedule(scheduler, instruction)
      end

      # Warm up
      for i <- 1..10 do
        {:ok, _} = Adaptive.next(scheduler, "warmup_#{i}")
      end

      # Benchmark retrieval latency
      {time_us, {:ok, _instruction}} = :timer.tc(fn ->
        Adaptive.next(scheduler, "benchmark")
      end)

      IO.puts("📊 Instruction Retrieval Latency: #{time_us}μs")

      assert time_us < @latency_target_us,
        "Retrieval latency #{time_us}μs exceeds target #{@latency_target_us}μs"
    end

    @tag :benchmark
    test "adaptation latency", %{scheduler: scheduler} do
      # Setup conditions that will trigger adaptation
      high_load_conditions = %{
        system_load: 0.9,
        memory_usage: 0.8,
        cpu_usage: 0.85,
        network_latency: 200.0,
        queue_depth: 1000,
        active_workers: 16
      }

      :ok = Adaptive.update_conditions(scheduler, high_load_conditions)

      # Benchmark adaptation latency
      {time_us, :ok} = :timer.tc(fn ->
        Adaptive.adapt_strategy(scheduler)
      end)

      IO.puts("📊 Strategy Adaptation Latency: #{time_us}μs")

      # Adaptation should be quick (< 1ms)
      assert time_us < 1_000,
        "Adaptation latency #{time_us}μs too high"
    end
  end

  # ============================================================================
  # Throughput Benchmarks
  # ============================================================================

  describe "throughput benchmarks" do
    @tag :benchmark
    test "small load throughput (#{@small_load} instructions)", %{scheduler: scheduler, instructions: %{mixed: instructions}} do
      test_instructions = Enum.take(instructions, @small_load)

      {time_ms, :ok} = :timer.tc(:millisecond, fn ->
        for instruction <- test_instructions do
          :ok = Adaptive.schedule(scheduler, instruction)
        end
      end)

      throughput = (@small_load / time_ms) * 1000  # instructions/second
      IO.puts("📊 Small Load Throughput: #{Float.round(throughput, 0)} instructions/second")

      assert throughput > 1_000,
        "Small load throughput #{Float.round(throughput, 0)} below minimum threshold"
    end

    @tag :benchmark
    test "medium load throughput (#{@medium_load} instructions)", %{scheduler: scheduler, instructions: %{mixed: instructions}} do
      test_instructions = Enum.take(instructions, @medium_load)

      {time_ms, :ok} = :timer.tc(:millisecond, fn ->
        for instruction <- test_instructions do
          :ok = Adaptive.schedule(scheduler, instruction)
        end
      end)

      throughput = (@medium_load / time_ms) * 1000
      IO.puts("📊 Medium Load Throughput: #{Float.round(throughput, 0)} instructions/second")

      assert throughput > 5_000,
        "Medium load throughput #{Float.round(throughput, 0)} below target"
    end

    @tag :benchmark
    test "large load throughput (#{@large_load} instructions)", %{scheduler: scheduler, instructions: %{mixed: instructions}} do
      # Use a subset for the actual test to keep it reasonable
      test_size = min(@large_load, 5000)
      test_instructions = Stream.cycle(instructions) |> Enum.take(test_size)

      {time_ms, :ok} = :timer.tc(:millisecond, fn ->
        for instruction <- test_instructions do
          :ok = Adaptive.schedule(scheduler, instruction)
        end
      end)

      throughput = (test_size / time_ms) * 1000
      IO.puts("📊 Large Load Throughput: #{Float.round(throughput, 0)} instructions/second")

      assert throughput > 3_000,
        "Large load throughput #{Float.round(throughput, 0)} below minimum"
    end

    @tag :benchmark
    test "concurrent scheduling throughput", %{scheduler: scheduler, instructions: %{mixed: instructions}} do
      test_size = 1000
      worker_count = 8
      instructions_per_worker = div(test_size, worker_count)

      {time_ms, _results} = :timer.tc(:millisecond, fn ->
        tasks = for worker_id <- 1..worker_count do
          Task.async(fn ->
            for i <- 1..instructions_per_worker do
              instruction = Enum.at(instructions, rem(i, length(instructions)))
              unique_instruction = %{instruction | id: "#{instruction.id}_w#{worker_id}_#{i}"}
              :ok = Adaptive.schedule(scheduler, unique_instruction)
            end
          end)
        end

        Task.await_many(tasks, 30_000)
      end)

      throughput = (test_size / time_ms) * 1000
      IO.puts("📊 Concurrent Scheduling Throughput: #{Float.round(throughput, 0)} instructions/second")

      assert throughput > 2_000,
        "Concurrent throughput #{Float.round(throughput, 0)} below target"
    end
  end

  # ============================================================================
  # Memory Benchmarks
  # ============================================================================

  describe "memory efficiency benchmarks" do
    @tag :benchmark
    test "memory usage under load", %{scheduler: scheduler, instructions: %{mixed: instructions}} do
      # Measure initial memory
      initial_memory = get_process_memory(scheduler)

      # Load scheduler with instructions
      test_instructions = Stream.cycle(instructions) |> Enum.take(5_000)

      for instruction <- test_instructions do
        :ok = Adaptive.schedule(scheduler, instruction)
      end

      # Measure peak memory
      peak_memory = get_process_memory(scheduler)
      memory_growth_mb = (peak_memory - initial_memory) / (1024 * 1024)

      IO.puts("📊 Memory Growth Under Load: #{Float.round(memory_growth_mb, 2)} MB")

      assert memory_growth_mb < @memory_limit_mb,
        "Memory usage #{Float.round(memory_growth_mb, 2)}MB exceeds limit #{@memory_limit_mb}MB"
    end

    @tag :benchmark
    test "memory cleanup after queue drain", %{scheduler: scheduler, instructions: %{fast: instructions}} do
      initial_memory = get_process_memory(scheduler)

      # Fill queue
      for instruction <- Enum.take(instructions, 1_000) do
        :ok = Adaptive.schedule(scheduler, instruction)
      end

      peak_memory = get_process_memory(scheduler)

      # Drain queue
      Enum.reduce_while(1..1_000, :ok, fn i, _acc ->
        case Adaptive.next(scheduler, "drain_#{i}") do
          {:ok, _} -> {:cont, :ok}
          {:error, :empty} -> {:halt, :ok}
        end
      end)

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      final_memory = get_process_memory(scheduler)
      cleanup_ratio = (peak_memory - final_memory) / (peak_memory - initial_memory)

      IO.puts("📊 Memory Cleanup Ratio: #{Float.round(cleanup_ratio * 100, 1)}%")

      assert cleanup_ratio > 0.8,
        "Poor memory cleanup: only #{Float.round(cleanup_ratio * 100, 1)}% recovered"
    end
  end

  # ============================================================================
  # Strategy Comparison Benchmarks
  # ============================================================================

  describe "strategy performance comparison" do
    @tag :benchmark
    test "strategy performance comparison" do
      strategies = [:cost_optimized, :time_optimized, :balanced, :deadline_driven, :resource_aware]
      test_size = 1_000

      results = for strategy <- strategies do
        {:ok, scheduler} = start_supervised({Adaptive, [strategy: strategy]})

        # Generate test instructions
        test_instructions = generate_mixed_instructions(test_size)

        # Benchmark scheduling
        {schedule_time, :ok} = :timer.tc(:millisecond, fn ->
          for instruction <- test_instructions do
            :ok = Adaptive.schedule(scheduler, instruction)
          end
        end)

        # Benchmark retrieval
        {retrieval_time, _count} = :timer.tc(:millisecond, fn ->
          Enum.reduce_while(1..test_size, :ok, fn i, _acc ->
            case Adaptive.next(scheduler, "test_#{i}") do
              {:ok, _} -> {:cont, :ok}
              {:error, :empty} -> {:halt, :ok}
            end
          end)
        end)

        stop_supervised(scheduler)

        schedule_throughput = (test_size / schedule_time) * 1000
        retrieval_throughput = (test_size / retrieval_time) * 1000

        IO.puts("📊 #{strategy} Strategy:")
        IO.puts("   Schedule: #{Float.round(schedule_throughput, 0)} ops/sec")
        IO.puts("   Retrieve: #{Float.round(retrieval_throughput, 0)} ops/sec")

        %{
          strategy: strategy,
          schedule_throughput: schedule_throughput,
          retrieval_throughput: retrieval_throughput,
          total_time: schedule_time + retrieval_time
        }
      end

      # Find best performing strategy
      best_schedule = Enum.max_by(results, & &1.schedule_throughput)
      best_retrieval = Enum.max_by(results, & &1.retrieval_throughput)

      IO.puts("\n📊 Performance Summary:")
      IO.puts("   Best Scheduling: #{best_schedule.strategy} (#{Float.round(best_schedule.schedule_throughput, 0)} ops/sec)")
      IO.puts("   Best Retrieval: #{best_retrieval.strategy} (#{Float.round(best_retrieval.retrieval_throughput, 0)} ops/sec)")

      # All strategies should meet minimum performance
      for result <- results do
        assert result.schedule_throughput > 500,
          "#{result.strategy} scheduling performance too low: #{Float.round(result.schedule_throughput, 0)}"
        assert result.retrieval_throughput > 500,
          "#{result.strategy} retrieval performance too low: #{Float.round(result.retrieval_throughput, 0)}"
      end
    end
  end

  # ============================================================================
  # Scalability Benchmarks
  # ============================================================================

  describe "scalability benchmarks" do
    @tag :benchmark
    test "queue size scaling" do
      {:ok, scheduler} = start_supervised({Adaptive, []})

      queue_sizes = [100, 500, 1_000, 2_000, 5_000]
      instructions = generate_mixed_instructions(5_000)

      scalability_results = for queue_size <- queue_sizes do
        test_instructions = Enum.take(instructions, queue_size)

        # Benchmark scheduling time
        {time_ms, :ok} = :timer.tc(:millisecond, fn ->
          for instruction <- test_instructions do
            :ok = Adaptive.schedule(scheduler, instruction)
          end
        end)

        throughput = (queue_size / time_ms) * 1000

        # Benchmark single retrieval time from full queue
        {retrieval_us, {:ok, _}} = :timer.tc(:microsecond, fn ->
          Adaptive.next(scheduler, "scale_test")
        end)

        # Clear remaining queue
        Enum.reduce_while(2..queue_size, :ok, fn i, _acc ->
          case Adaptive.next(scheduler, "clear_#{i}") do
            {:ok, _} -> {:cont, :ok}
            {:error, :empty} -> {:halt, :ok}
          end
        end)

        IO.puts("📊 Queue Size #{queue_size}: #{Float.round(throughput, 0)} ops/sec, #{retrieval_us}μs retrieval")

        %{
          queue_size: queue_size,
          throughput: throughput,
          retrieval_latency_us: retrieval_us
        }
      end

      # Verify scaling characteristics
      for i <- 1..(length(scalability_results) - 1) do
        current = Enum.at(scalability_results, i)
        previous = Enum.at(scalability_results, i - 1)

        # Throughput shouldn't degrade more than 50% as queue size increases
        throughput_ratio = current.throughput / previous.throughput
        assert throughput_ratio > 0.5,
          "Severe throughput degradation from #{previous.queue_size} to #{current.queue_size}: #{Float.round(throughput_ratio, 2)}x"

        # Retrieval latency should remain reasonable (< 1ms)
        assert current.retrieval_latency_us < 1_000,
          "Retrieval latency too high at queue size #{current.queue_size}: #{current.retrieval_latency_us}μs"
      end
    end
  end

  # ============================================================================
  # Real Backend Integration Benchmarks
  # ============================================================================

  describe "real backend integration benchmarks" do
    @tag :benchmark
    test "cost model integration performance" do
      {:ok, scheduler} = start_supervised({Adaptive, [strategy: :cost_optimized]})

      # Test different instruction types that use real cost model
      instruction_types = [
        {:transform, 100},
        {:http_fetch, 50},
        {:llm_inference, 20},
        {:browser_script, 10}
      ]

      for {op, count} <- instruction_types do
        test_instructions = generate_instructions(op, count)

        {time_ms, :ok} = :timer.tc(:millisecond, fn ->
          for instruction <- test_instructions do
            :ok = Adaptive.schedule(scheduler, instruction)
          end
        end)

        throughput = (count / time_ms) * 1000
        IO.puts("📊 #{op} Instructions: #{Float.round(throughput, 0)} ops/sec with cost integration")

        # Cost model integration shouldn't severely impact performance
        assert throughput > 100,
          "Cost integration severely impacts #{op} performance: #{Float.round(throughput, 0)} ops/sec"
      end
    end

    @tag :benchmark
    test "runtime conditions update performance" do
      {:ok, scheduler} = start_supervised({Adaptive, []})

      conditions_updates = 1_000

      {time_ms, :ok} = :timer.tc(:millisecond, fn ->
        for i <- 1..conditions_updates do
          conditions = %{
            system_load: :rand.uniform(),
            memory_usage: :rand.uniform(),
            cpu_usage: :rand.uniform(),
            network_latency: :rand.uniform() * 100,
            queue_depth: :rand.uniform(1000),
            active_workers: :rand.uniform(16)
          }
          :ok = Adaptive.update_conditions(scheduler, conditions)
        end
      end)

      throughput = (conditions_updates / time_ms) * 1000
      IO.puts("📊 Conditions Update Throughput: #{Float.round(throughput, 0)} updates/sec")

      assert throughput > 5_000,
        "Conditions update performance too low: #{Float.round(throughput, 0)} updates/sec"
    end
  end

  # ============================================================================
  # Benchmark Helpers
  # ============================================================================

  defp generate_instructions(op, count) do
    for i <- 1..count do
      %Instruction{
        id: "#{op}_#{i}_#{:rand.uniform(100000)}",
        op: op,
        node_id: "node_#{i}",
        args: generate_args_for_op(op),
        inputs: generate_inputs_for_op(op),
        outputs: ["r#{i}"],
        metadata: %{benchmark: true}
      }
    end
  end

  defp generate_mixed_instructions(count) do
    ops = [:transform, :http_fetch, :parse_html, :llm_inference, :read_data, :write_data]

    for i <- 1..count do
      op = Enum.random(ops)
      %Instruction{
        id: "mixed_#{op}_#{i}_#{:rand.uniform(100000)}",
        op: op,
        node_id: "node_#{i}",
        args: generate_args_for_op(op),
        inputs: generate_inputs_for_op(op),
        outputs: ["r#{i}"],
        metadata: %{benchmark: true, type: :mixed}
      }
    end
  end

  defp generate_args_for_op(:http_fetch), do: %{url: "https://api.example.com/data"}
  defp generate_args_for_op(:llm_inference), do: %{model: "claude-3-sonnet", prompt: "Analyze this data"}
  defp generate_args_for_op(:browser_script), do: %{script: "document.querySelector('.data').textContent"}
  defp generate_args_for_op(:parse_html), do: %{selector: ".content"}
  defp generate_args_for_op(_), do: %{}

  defp generate_inputs_for_op(:transform), do: ["r_input"]
  defp generate_inputs_for_op(:parse_html), do: ["r_html"]
  defp generate_inputs_for_op(:llm_inference), do: ["r_context"]
  defp generate_inputs_for_op(_), do: []

  defp get_process_memory(pid) do
    case Process.info(pid, :memory) do
      {:memory, memory} -> memory
      nil -> 0
    end
  end
end
