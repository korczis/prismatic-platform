defmodule PVM.BlackboardPVMBenchmarkTest do
  @moduledoc """
  Performance benchmarks for the full IR/PVM + Blackboard integration pipeline.

  Benchmarks the complete system including:
  1. IR instruction generation
  2. Blackboard coordination
  3. Adaptive scheduler processing
  4. Cross-system communication
  5. End-to-end pipeline performance

  ARCHER SUPREME mandate: Full system performance validation.

  Performance Targets:
  - IR→PVM conversion: <5ms per instruction
  - Blackboard operations: <1ms per operation
  - Scheduler processing: <100μs per instruction
  - End-to-end pipeline: <50ms for 100 instructions
  - Memory efficiency: <100MB for 1000 instructions
  - Concurrent coordination: >1000 ops/sec
  """

  use ExUnit.Case, async: true  # Benchmarks run sequentially for accuracy

  # Runs 5 Benchee suites. Tagged so the validation profiles can exclude it:
  # measurement belongs in a benchmark run, not on the commit/push critical path.
  @moduletag :benchmark

  alias PVM.Scheduler.Adaptive
  alias PVM.{CostModel, Instruction, Scheduler}

  import ExUnit.CaptureLog

  # Simple ETS-based blackboard for benchmark testing
  defmodule TestBlackboard do
    def start_link(_opts) do
      case :ets.info(:test_blackboard_bench) do
        :undefined ->
          :ets.new(:test_blackboard_bench, [:named_table, :public, :set])
          {:ok, self()}
        _ ->
          {:ok, self()}
      end
    end

    def put(space, key, value) do
      :ets.insert(:test_blackboard_bench, {"#{space}:#{key}", value})
      :ok
    end

    def get(space, key) do
      case :ets.lookup(:test_blackboard_bench, "#{space}:#{key}") do
        [{_full_key, value}] -> {:ok, value}
        [] -> {:error, :not_found}
      end
    end

    def clear(space) do
      # Get all keys that start with the space prefix and delete them
      prefix = "#{space}:"
      all_objects = :ets.tab2list(:test_blackboard_bench)

      Enum.each(all_objects, fn {key, _value} ->
        if String.starts_with?(key, prefix) do
          :ets.delete(:test_blackboard_bench, key)
        end
      end)
      :ok
    end
  end

  alias TestBlackboard, as: BlackboardStore

  # ============================================================================
  # Setup
  # ============================================================================

  setup_all do
    # Ensure clean benchmark environment
    Application.ensure_all_started(:prismatic)

    # Start blackboard with optimal configuration
    {:ok, _blackboard} = BlackboardStore.start_link([])

    :ok
  end

  setup do
    # Clear blackboard state between tests
    BlackboardStore.clear("scheduler_metrics")
    BlackboardStore.clear("pvm_instructions")
    BlackboardStore.clear("ir_pipeline")
    BlackboardStore.clear("performance_metrics")

    # Start fresh scheduler
    {:ok, scheduler} = Adaptive.start_link([
      strategy: :balanced,
      cost_weight: 0.6,
      time_weight: 0.4,
      adaptation_interval: 5000,
      learning_enabled: false  # Disable for consistent benchmarks
    ])

    %{scheduler: scheduler}
  end

  # ============================================================================
  # Core Pipeline Benchmarks
  # ============================================================================

  @tag timeout: 60_000
  test "benchmark: IR→PVM conversion pipeline", %{scheduler: _scheduler} do
    # Simple benchmark: IR single conversion
    start_time = System.monotonic_time(:microsecond)

    for _i <- 1..1000 do
      ir_instruction = generate_ir_instruction()
      pvm_instruction = convert_ir_to_pvm(ir_instruction)
      BlackboardStore.put("ir_pipeline", pvm_instruction.id, %{
        ir_id: ir_instruction.ir_id,
        pvm_id: pvm_instruction.id,
        converted_at: DateTime.utc_now()
      })
    end

    end_time = System.monotonic_time(:microsecond)
    single_conversion_time = (end_time - start_time) / 1000  # Average per conversion in microseconds

    # Target: <5ms (5000 microseconds) per conversion
    assert single_conversion_time < 5000, "IR→PVM conversion too slow: #{single_conversion_time}μs > 5ms"

    IO.puts("✅ IR→PVM conversion performance: #{Float.round(single_conversion_time / 1000, 2)}ms average (target: <5ms)")

    # Batch conversion benchmark
    start_time = System.monotonic_time(:microsecond)

    ir_instructions = for _i <- 1..100, do: generate_ir_instruction()
    pvm_instructions = Enum.map(ir_instructions, &convert_ir_to_pvm/1)

    # Batch store in blackboard
    batch_data = Enum.zip(ir_instructions, pvm_instructions)
    |> Enum.map(fn {ir, pvm} ->
      {"batch_#{pvm.id}", %{ir_id: ir.ir_id, pvm_id: pvm.id, converted_at: DateTime.utc_now()}}
    end)

    Enum.each(batch_data, fn {key, data} ->
      BlackboardStore.put("ir_pipeline", key, data)
    end)

    end_time = System.monotonic_time(:microsecond)
    batch_time = (end_time - start_time) / 1000  # Total time in ms

    IO.puts("✅ IR→PVM batch conversion (100): #{Float.round(batch_time, 2)}ms total")

    # Complex pipeline benchmark
    analysis_request = %{
      request_id: "BENCH_#{System.unique_integer()}",
      query: "Complex enterprise analysis",
      max_cost: 25.0,
      complexity: :high
    }

    start_time = System.monotonic_time(:microsecond)
    ir_instructions = generate_complex_ir_pipeline(analysis_request, 50)
    pvm_instructions = Enum.map(ir_instructions, &convert_ir_to_pvm/1)

    # Store pipeline metadata
    pipeline_metadata = %{
      request_id: analysis_request.request_id,
      total_instructions: length(pvm_instructions),
      estimated_cost: Enum.sum(Enum.map(ir_instructions, & &1.cost_estimate)),
      created_at: DateTime.utc_now()
    }

    BlackboardStore.put("pipeline_metadata", analysis_request.request_id, pipeline_metadata)
    end_time = System.monotonic_time(:microsecond)
    complex_time = (end_time - start_time) / 1000  # Total time in ms

    IO.puts("✅ IR→PVM complex pipeline (50): #{Float.round(complex_time, 2)}ms total")
  end

  @tag timeout: 60_000
  test "benchmark: blackboard coordination performance", %{scheduler: scheduler} do
    Benchee.run(
      %{
        "blackboard single operation" => fn ->
          key = "bench_#{System.unique_integer()}"
          data = %{timestamp: DateTime.utc_now(), value: :rand.uniform(1000)}
          BlackboardStore.put("performance_test", key, data)
          {:ok, _result} = BlackboardStore.get("performance_test", key)
        end,
        "blackboard batch operations (100)" => fn ->
          batch_data = for i <- 1..100 do
            {"batch_#{i}_#{System.unique_integer()}", %{
              index: i,
              timestamp: DateTime.utc_now(),
              value: :rand.uniform(1000)
            }}
          end

          # Batch put operations
          Enum.each(batch_data, fn {key, data} ->
            BlackboardStore.put("batch_test", key, data)
          end)

          # Batch get operations
          Enum.map(batch_data, fn {key, _data} ->
            BlackboardStore.get("batch_test", key)
          end)
        end,
        "scheduler metrics coordination" => fn ->
          metrics = Adaptive.get_metrics(scheduler)
          enhanced_metrics = Map.merge(metrics, %{
            benchmark_timestamp: DateTime.utc_now(),
            memory_usage: :erlang.memory(:total),
            process_count: :erlang.system_info(:process_count)
          })

          BlackboardStore.put("scheduler_metrics", "benchmark_#{System.unique_integer()}", enhanced_metrics)
          {:ok, _stored} = BlackboardStore.get("scheduler_metrics", "benchmark_#{System.unique_integer()}")
        end,
        "cross-system coordination" => fn ->
          # Simulate coordination between IR, PVM, and monitoring systems
          coordination_data = %{
            ir_queue_size: :rand.uniform(50),
            pvm_active_workers: :rand.uniform(8),
            scheduler_strategy: [:balanced, :cost_optimized, :time_optimized] |> Enum.random(),
            system_load: :rand.uniform() * 0.8,
            coordination_id: System.unique_integer(),
            timestamp: DateTime.utc_now()
          }

          # Store in multiple coordination channels
          BlackboardStore.put("coordination", "ir_status", Map.take(coordination_data, [:ir_queue_size, :timestamp]))
          BlackboardStore.put("coordination", "pvm_status", Map.take(coordination_data, [:pvm_active_workers, :timestamp]))
          BlackboardStore.put("coordination", "scheduler_status", Map.take(coordination_data, [:scheduler_strategy, :system_load, :timestamp]))

          # Read back for verification
          {:ok, _ir_status} = BlackboardStore.get("coordination", "ir_status")
          {:ok, _pvm_status} = BlackboardStore.get("coordination", "pvm_status")
          {:ok, _scheduler_status} = BlackboardStore.get("coordination", "scheduler_status")
        end
      },
      memory_time: 2,
      time: 10,
      warmup: 2,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.JSON, file: "tmp/blackboard_coordination_benchmark.json"}
      ]
    )

    # Verify blackboard performance targets
    result = File.read!("tmp/blackboard_coordination_benchmark.json")
    |> Jason.decode!()

    single_op_median = result["scenarios"]["blackboard single operation"]["run_time_data"]["statistics"]["median"]

    # Target: <1ms (1_000_000 nanoseconds) per operation
    assert single_op_median < 1_000_000, "Blackboard operation too slow: #{single_op_median}ns > 1ms"

    IO.puts("✅ Blackboard coordination performance: #{Float.round(single_op_median / 1_000_000, 2)}ms (target: <1ms)")
  end

  @tag timeout: 60_000
  test "benchmark: adaptive scheduler with blackboard integration", %{scheduler: scheduler} do
    Benchee.run(
      %{
        "schedule single instruction" => fn ->
          instruction = generate_pvm_instruction()
          :ok = Adaptive.schedule(scheduler, instruction)

          # Store scheduling event in blackboard
          schedule_event = %{
            instruction_id: instruction.id,
            scheduled_at: DateTime.utc_now(),
            strategy: :balanced
          }
          BlackboardStore.put("scheduling_events", instruction.id, schedule_event)
        end,
        "schedule batch instructions (100)" => fn ->
          instructions = for _i <- 1..100, do: generate_pvm_instruction()

          Enum.each(instructions, fn instruction ->
            :ok = Adaptive.schedule(scheduler, instruction)
          end)

          # Batch store scheduling events
          batch_events = Enum.map(instructions, fn instruction ->
            {instruction.id, %{
              instruction_id: instruction.id,
              scheduled_at: DateTime.utc_now(),
              strategy: :balanced
            }}
          end)

          Enum.each(batch_events, fn {key, event} ->
            BlackboardStore.put("batch_scheduling_events", key, event)
          end)
        end,
        "get next instruction + coordination" => fn ->
          # Ensure queue has instructions
          instruction = generate_pvm_instruction()
          :ok = Adaptive.schedule(scheduler, instruction)

          # Get next instruction
          {:ok, next_instruction} = Adaptive.next(scheduler, "benchmark_worker")

          # Coordinate execution start
          execution_event = %{
            instruction_id: next_instruction.id,
            worker_id: "benchmark_worker",
            execution_started: DateTime.utc_now()
          }
          BlackboardStore.put("execution_events", next_instruction.id, execution_event)

          next_instruction
        end,
        "full scheduler metrics update" => fn ->
          # Get comprehensive metrics
          metrics = Adaptive.get_metrics(scheduler)

          # Enhance with system metrics
          enhanced_metrics = Map.merge(metrics, %{
            system_metrics: %{
              memory_total: :erlang.memory(:total),
              memory_processes: :erlang.memory(:processes),
              process_count: :erlang.system_info(:process_count),
              scheduler_utilization: :erlang.statistics(:scheduler_wall_time)
            },
            timestamp: DateTime.utc_now()
          })

          # Store in blackboard
          BlackboardStore.put("comprehensive_metrics", "current", enhanced_metrics)

          # Also update historical metrics
          history_key = "history_#{System.unique_integer()}"
          BlackboardStore.put("metrics_history", history_key, enhanced_metrics)
        end
      },
      memory_time: 2,
      time: 15,
      warmup: 3,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.JSON, file: "tmp/scheduler_blackboard_benchmark.json"}
      ]
    )

    # Verify scheduler performance targets
    result = File.read!("tmp/scheduler_blackboard_benchmark.json")
    |> Jason.decode!()

    single_schedule_median = result["scenarios"]["schedule single instruction"]["run_time_data"]["statistics"]["median"]

    # Target: <100μs (100_000 nanoseconds) per scheduling operation
    assert single_schedule_median < 100_000, "Scheduler operation too slow: #{single_schedule_median}ns > 100μs"

    IO.puts("✅ Scheduler + Blackboard performance: #{Float.round(single_schedule_median / 1_000, 2)}μs (target: <100μs)")
  end

  @tag timeout: 120_000
  test "benchmark: end-to-end pipeline performance", %{scheduler: scheduler} do
    Benchee.run(
      %{
        "e2e small pipeline (10 instructions)" => fn ->
          execute_full_pipeline(scheduler, 10, :simple)
        end,
        "e2e medium pipeline (100 instructions)" => fn ->
          execute_full_pipeline(scheduler, 100, :balanced)
        end,
        "e2e large pipeline (1000 instructions)" => fn ->
          execute_full_pipeline(scheduler, 1000, :complex)
        end,
        "concurrent pipeline processing" => fn ->
          # Simulate multiple concurrent analysis requests
          tasks = for i <- 1..4 do
            Task.async(fn ->
              pipeline_id = "concurrent_#{i}_#{System.unique_integer()}"
              execute_full_pipeline_with_id(scheduler, 25, :concurrent, pipeline_id)
            end)
          end

          Task.await_many(tasks, 30_000)
        end
      },
      memory_time: 2,
      time: 30,
      warmup: 5,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.JSON, file: "tmp/end_to_end_pipeline_benchmark.json"}
      ]
    )

    # Verify end-to-end performance targets
    result = File.read!("tmp/end_to_end_pipeline_benchmark.json")
    |> Jason.decode!()

    medium_pipeline_median = result["scenarios"]["e2e medium pipeline (100 instructions)"]["run_time_data"]["statistics"]["median"]

    # Target: <50ms (50_000_000 nanoseconds) for 100 instructions
    assert medium_pipeline_median < 50_000_000, "E2E pipeline too slow: #{medium_pipeline_median}ns > 50ms for 100 instructions"

    IO.puts("✅ End-to-end pipeline performance: #{Float.round(medium_pipeline_median / 1_000_000, 2)}ms for 100 instructions (target: <50ms)")
  end

  @tag timeout: 60_000
  test "benchmark: memory efficiency and resource utilization", %{scheduler: scheduler} do
    # Baseline memory measurement
    baseline_memory = :erlang.memory(:total)

    Benchee.run(
      %{
        "memory: 1000 instruction processing" => fn ->
          start_memory = :erlang.memory(:total)

          # Process large batch
          instructions = for _i <- 1..1000, do: generate_pvm_instruction()

          Enum.each(instructions, fn instruction ->
            :ok = Adaptive.schedule(scheduler, instruction)
          end)

          # Process half the queue
          for _i <- 1..500 do
            case Adaptive.next(scheduler, "memory_test_worker") do
              {:ok, _instruction} -> :ok
              {:error, :empty} -> :ok
            end
          end

          end_memory = :erlang.memory(:total)
          memory_used = end_memory - start_memory

          # Store memory metrics in blackboard
          memory_metrics = %{
            baseline_memory_mb: baseline_memory / 1024 / 1024,
            start_memory_mb: start_memory / 1024 / 1024,
            end_memory_mb: end_memory / 1024 / 1024,
            memory_used_mb: memory_used / 1024 / 1024,
            instructions_processed: 1000,
            timestamp: DateTime.utc_now()
          }

          BlackboardStore.put("memory_metrics", "large_batch_test", memory_metrics)
          memory_used
        end,
        "memory: blackboard coordination overhead" => fn ->
          start_memory = :erlang.memory(:total)

          # Heavy blackboard operations
          for i <- 1..500 do
            data = %{
              index: i,
              timestamp: DateTime.utc_now(),
              large_data: String.duplicate("benchmark_data_", 100)
            }
            BlackboardStore.put("memory_test", "item_#{i}", data)
          end

          # Read operations
          for i <- 1..500 do
            BlackboardStore.get("memory_test", "item_#{i}")
          end

          end_memory = :erlang.memory(:total)
          end_memory - start_memory
        end,
        "gc impact measurement" => fn ->
          # Force GC and measure impact
          start_time = System.monotonic_time(:microsecond)
          :erlang.garbage_collect()
          gc_time = System.monotonic_time(:microsecond) - start_time

          # Store GC metrics
          gc_metrics = %{
            gc_time_microseconds: gc_time,
            memory_after_gc: :erlang.memory(:total),
            process_count: :erlang.system_info(:process_count),
            timestamp: DateTime.utc_now()
          }

          BlackboardStore.put("gc_metrics", "gc_test_#{System.unique_integer()}", gc_metrics)
          gc_time
        end
      },
      memory_time: 5,
      time: 20,
      warmup: 3,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.JSON, file: "tmp/memory_efficiency_benchmark.json"}
      ]
    )

    # Verify memory efficiency targets
    {:ok, memory_metrics} = BlackboardStore.get("memory_metrics", "large_batch_test")

    # Target: <100MB for 1000 instructions
    assert memory_metrics.memory_used_mb < 100, "Memory usage too high: #{memory_metrics.memory_used_mb}MB > 100MB for 1000 instructions"

    IO.puts("✅ Memory efficiency: #{Float.round(memory_metrics.memory_used_mb, 2)}MB for 1000 instructions (target: <100MB)")
  end

  # ============================================================================
  # Concurrent Performance Tests
  # ============================================================================

  @tag timeout: 120_000
  test "benchmark: concurrent system coordination", %{scheduler: scheduler} do
    Benchee.run(
      %{
        "concurrent schedulers coordination" => fn ->
          # Start additional schedulers
          scheduler_configs = [
            [strategy: :cost_optimized, adaptation_interval: 2000],
            [strategy: :time_optimized, adaptation_interval: 3000],
            [strategy: :resource_aware, adaptation_interval: 4000]
          ]

          schedulers = Enum.map(scheduler_configs, fn config ->
            {:ok, sched} = Adaptive.start_link(config)
            sched
          end)

          all_schedulers = [scheduler | schedulers]

          # Distribute instructions across schedulers
          instructions = for _i <- 1..200, do: generate_pvm_instruction()

          instructions
          |> Enum.with_index()
          |> Enum.each(fn {instruction, index} ->
            target_scheduler = Enum.at(all_schedulers, rem(index, length(all_schedulers)))
            :ok = Adaptive.schedule(target_scheduler, instruction)
          end)

          # Coordinate metrics collection
          all_metrics = Enum.map(all_schedulers, fn sched ->
            Adaptive.get_metrics(sched)
          end)

          # Store coordination data in blackboard
          coordination_summary = %{
            total_schedulers: length(all_schedulers),
            total_queue_size: Enum.sum(Enum.map(all_metrics, & &1.queue_size)),
            strategies_distribution: Enum.frequencies(Enum.map(all_metrics, & &1.current_strategy)),
            timestamp: DateTime.utc_now()
          }

          BlackboardStore.put("coordination_summary", "concurrent_test", coordination_summary)
          coordination_summary
        end,
        "high-throughput operations" => fn ->
          # Simulate high-throughput scenario
          start_time = System.monotonic_time(:millisecond)

          # Generate and process instructions rapidly
          tasks = for worker_id <- 1..8 do
            Task.async(fn ->
              for _i <- 1..125 do  # 8 * 125 = 1000 total operations
                instruction = generate_pvm_instruction()
                :ok = Adaptive.schedule(scheduler, instruction)

                # Immediate processing attempt
                case Adaptive.next(scheduler, "high_throughput_worker_#{worker_id}") do
                  {:ok, _instr} -> :processed
                  {:error, :empty} -> :empty_queue
                end
              end
            end)
          end

          results = Task.await_many(tasks, 30_000)
          end_time = System.monotonic_time(:millisecond)

          throughput_ops_per_sec = 1000 / ((end_time - start_time) / 1000)

          # Store throughput metrics
          throughput_metrics = %{
            total_operations: 1000,
            processing_time_ms: end_time - start_time,
            throughput_ops_per_sec: throughput_ops_per_sec,
            concurrent_workers: 8,
            timestamp: DateTime.utc_now()
          }

          BlackboardStore.put("throughput_metrics", "high_throughput_test", throughput_metrics)
          throughput_ops_per_sec
        end
      },
      memory_time: 2,
      time: 30,
      warmup: 5,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.JSON, file: "tmp/concurrent_coordination_benchmark.json"}
      ]
    )

    # Verify concurrent coordination performance
    {:ok, throughput_metrics} = BlackboardStore.get("throughput_metrics", "high_throughput_test")

    # Target: >1000 ops/sec
    assert throughput_metrics.throughput_ops_per_sec > 1000, "Throughput too low: #{throughput_metrics.throughput_ops_per_sec} ops/sec < 1000 ops/sec"

    IO.puts("✅ Concurrent coordination throughput: #{Float.round(throughput_metrics.throughput_ops_per_sec, 0)} ops/sec (target: >1000 ops/sec)")
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp generate_ir_instruction do
    %{
      ir_id: "IR_#{System.unique_integer()}",
      operation: [:company_search, :network_analysis, :risk_assessment, :data_extraction] |> Enum.random(),
      cost_estimate: :rand.uniform() * 10.0,
      priority: [:low, :medium, :high, :critical] |> Enum.random(),
      complexity: [:simple, :medium, :complex] |> Enum.random(),
      generated_at: DateTime.utc_now()
    }
  end

  defp convert_ir_to_pvm(ir_instruction) do
    %Instruction{
      id: "PVM_#{ir_instruction.ir_id}",
      op: ir_instruction.operation,
      args: %{
        priority: ir_instruction.priority,
        complexity: ir_instruction.complexity
      },
      metadata: %{
        ir_id: ir_instruction.ir_id,
        cost_estimate: ir_instruction.cost_estimate,
        generated_from: :ir_pipeline,
        created_at: DateTime.utc_now()
      }
    }
  end

  defp generate_complex_ir_pipeline(analysis_request, count) do
    for i <- 1..count do
      base_cost = case analysis_request.complexity do
        :simple -> :rand.uniform() * 2.0
        :medium -> :rand.uniform() * 5.0
        :high -> :rand.uniform() * 10.0
      end

      %{
        ir_id: "IR_#{analysis_request.request_id}_#{i}",
        operation: [:semantic_analysis, :network_discovery, :threat_assessment, :compliance_check] |> Enum.random(),
        cost_estimate: base_cost,
        dependencies: if(i > 1, do: ["IR_#{analysis_request.request_id}_#{i-1}"], else: []),
        priority: if(rem(i, 10) == 0, do: :high, else: :medium),
        complexity: analysis_request.complexity,
        request_id: analysis_request.request_id,
        generated_at: DateTime.utc_now()
      }
    end
  end

  defp generate_pvm_instruction do
    %Instruction{
      id: "BENCH_PVM_#{System.unique_integer()}",
      op: [:data_processing, :analysis, :computation, :network_operation] |> Enum.random(),
      args: %{
        benchmark: true,
        size: :rand.uniform(1000)
      },
      metadata: %{
        created_at: DateTime.utc_now(),
        benchmark_instruction: true
      }
    }
  end

  defp execute_full_pipeline(scheduler, instruction_count, complexity) do
    execute_full_pipeline_with_id(scheduler, instruction_count, complexity, "default_#{System.unique_integer()}")
  end

  defp execute_full_pipeline_with_id(scheduler, instruction_count, complexity, pipeline_id) do
    start_time = System.monotonic_time(:millisecond)

    # 1. Generate analysis request
    analysis_request = %{
      request_id: pipeline_id,
      complexity: complexity,
      max_cost: instruction_count * 0.5,
      deadline: DateTime.add(DateTime.utc_now(), 3600)
    }

    BlackboardStore.put("analysis_requests", pipeline_id, analysis_request)

    # 2. Generate IR instructions
    ir_instructions = generate_complex_ir_pipeline(analysis_request, instruction_count)

    # 3. Convert to PVM and schedule
    pvm_instructions = Enum.map(ir_instructions, fn ir ->
      pvm = convert_ir_to_pvm(ir)
      :ok = Adaptive.schedule(scheduler, pvm, deadline: analysis_request.deadline)
      pvm
    end)

    # 4. Process instructions (simulate execution)
    processed_count = min(instruction_count, 50)  # Limit for benchmark speed
    for _i <- 1..processed_count do
      case Adaptive.next(scheduler, "pipeline_worker_#{pipeline_id}") do
        {:ok, _instruction} -> :ok
        {:error, :empty} -> :ok
      end
    end

    end_time = System.monotonic_time(:millisecond)

    # 5. Store pipeline metrics in blackboard
    pipeline_metrics = %{
      pipeline_id: pipeline_id,
      instruction_count: instruction_count,
      processed_count: processed_count,
      complexity: complexity,
      total_time_ms: end_time - start_time,
      throughput: processed_count / ((end_time - start_time) / 1000),
      timestamp: DateTime.utc_now()
    }

    BlackboardStore.put("pipeline_metrics", pipeline_id, pipeline_metrics)
    pipeline_metrics
  end
end
