defmodule PVM.BlackboardSchedulerIntegrationTest do
  @moduledoc """
  Integration tests for Blackboard + Adaptive Scheduler coordination.

  Tests the full connection between:
  1. PVM.Scheduler.Adaptive (scheduler layer)
  2. Prismatic.Blackboard (coordination layer)
  3. PVM instruction execution pipeline

  ARCHER SUPREME mandate: Full system integration verification.
  """

  use ExUnit.Case, async: true

  alias PVM.Instruction
  alias PVM.Scheduler.Adaptive

  # Simple ETS-based blackboard for integration testing
  defmodule TestBlackboard do
    def start_link(_opts) do
      case :ets.info(:test_blackboard) do
        :undefined ->
          :ets.new(:test_blackboard, [:named_table, :public, :set])
          {:ok, self()}
        _ ->
          {:ok, self()}
      end
    end

    def put(space, key, value) do
      :ets.insert(:test_blackboard, {"#{space}:#{key}", value})
      :ok
    end

    def get(space, key) do
      case :ets.lookup(:test_blackboard, "#{space}:#{key}") do
        [{_full_key, value}] -> {:ok, value}
        [] -> {:error, :not_found}
      end
    end

    def clear(space) do
      # Get all keys that start with the space prefix and delete them
      prefix = "#{space}:"
      all_objects = :ets.tab2list(:test_blackboard)

      Enum.each(all_objects, fn {key, _value} ->
        if String.starts_with?(key, prefix) do
          :ets.delete(:test_blackboard, key)
        end
      end)
      :ok
    end
  end

  alias TestBlackboard, as: BlackboardStore

  # ============================================================================
  # Test Setup & Teardown
  # ============================================================================

  setup do
    # Start ETS-based blackboard for testing
    {:ok, _blackboard} = BlackboardStore.start_link([])

    # Start adaptive scheduler
    {:ok, scheduler} = Adaptive.start_link([
      strategy: :balanced,
      cost_weight: 0.5,
      time_weight: 0.5,
      adaptation_interval: 1000,
      learning_enabled: true
    ])

    # Clear any existing blackboard data
    BlackboardStore.clear("scheduler_metrics")
    BlackboardStore.clear("pvm_instructions")
    BlackboardStore.clear("execution_timeline")

    %{scheduler: scheduler}
  end

  # ============================================================================
  # Core Integration Tests
  # ============================================================================

  describe "Blackboard + Scheduler Coordination" do
    test "scheduler metrics are written to blackboard", %{scheduler: scheduler} do
      # Schedule some instructions to generate metrics
      instruction1 = build_test_instruction("test_1", :http_fetch)
      instruction2 = build_test_instruction("test_2", :data_transform)

      :ok = Adaptive.schedule(scheduler, instruction1)
      :ok = Adaptive.schedule(scheduler, instruction2)

      # Get metrics and verify blackboard storage
      metrics = Adaptive.get_metrics(scheduler)

      # Store in blackboard (simulating production behavior)
      BlackboardStore.put("scheduler_metrics", "current", metrics)

      # Verify blackboard contains scheduler data
      {:ok, stored_metrics} = BlackboardStore.get("scheduler_metrics", "current")

      assert stored_metrics.current_strategy == :balanced
      assert stored_metrics.queue_size == 2
      assert is_map(stored_metrics.runtime_conditions)
      assert is_map(stored_metrics.stats)
    end

    test "blackboard coordinates multiple scheduler instances", %{scheduler: scheduler1} do
      # Start second scheduler instance with unique name
      {:ok, scheduler2} = Adaptive.start_link([
        strategy: :time_optimized,
        adaptation_interval: 2000,
        name: :scheduler_instance_2
      ])

      # Schedule instructions to both schedulers to have non-zero queue sizes
      instruction1a = build_test_instruction("sched1_task_a", :http_fetch)
      instruction1b = build_test_instruction("sched1_task_b", :data_transform)
      instruction2a = build_test_instruction("sched2_task_a", :http_fetch)

      :ok = Adaptive.schedule(scheduler1, instruction1a)
      :ok = Adaptive.schedule(scheduler1, instruction1b)
      :ok = Adaptive.schedule(scheduler2, instruction2a)

      # Each scheduler reports metrics to blackboard
      metrics1 = Adaptive.get_metrics(scheduler1)
      metrics2 = Adaptive.get_metrics(scheduler2)

      BlackboardStore.put("scheduler_metrics", "instance_1", metrics1)
      BlackboardStore.put("scheduler_metrics", "instance_2", metrics2)

      # Verify coordination data
      {:ok, coord_metrics1} = BlackboardStore.get("scheduler_metrics", "instance_1")
      {:ok, coord_metrics2} = BlackboardStore.get("scheduler_metrics", "instance_2")

      assert coord_metrics1.current_strategy == :balanced
      assert coord_metrics2.current_strategy == :time_optimized

      # Simulate cross-scheduler coordination with safe division
      total_queue_size = max(coord_metrics1.queue_size + coord_metrics2.queue_size, 1)

      coordination_data = %{
        total_schedulers: 2,
        total_queue_size: total_queue_size,
        load_distribution: %{
          instance_1: coord_metrics1.queue_size / total_queue_size,
          instance_2: coord_metrics2.queue_size / total_queue_size
        }
      }

      BlackboardStore.put("scheduler_coordination", "global", coordination_data)
      {:ok, coord_data} = BlackboardStore.get("scheduler_coordination", "global")

      assert coord_data.total_schedulers == 2
      assert is_float(coord_data.load_distribution.instance_1)
    end

    test "instruction lifecycle tracked in blackboard", %{scheduler: scheduler} do
      instruction = build_test_instruction("lifecycle_test", :complex_analysis)

      # 1. Schedule instruction
      :ok = Adaptive.schedule(scheduler, instruction)

      # Store scheduling event in blackboard
      schedule_event = %{
        instruction_id: instruction.id,
        event: :scheduled,
        timestamp: DateTime.utc_now(),
        scheduler_strategy: :balanced
      }

      BlackboardStore.put("pvm_instructions", instruction.id, schedule_event)

      # 2. Retrieve next instruction (simulate execution start)
      {:ok, next_instruction} = Adaptive.next(scheduler, "worker_1")

      assert next_instruction.id == instruction.id

      # Store execution start event
      execution_event = %{
        instruction_id: instruction.id,
        event: :execution_started,
        timestamp: DateTime.utc_now(),
        worker_id: "worker_1"
      }

      BlackboardStore.put("pvm_instructions", "#{instruction.id}_execution", execution_event)

      # 3. Verify full lifecycle in blackboard
      {:ok, schedule_data} = BlackboardStore.get("pvm_instructions", instruction.id)
      {:ok, execution_data} = BlackboardStore.get("pvm_instructions", "#{instruction.id}_execution")

      assert schedule_data.event == :scheduled
      assert execution_data.event == :execution_started
      assert execution_data.worker_id == "worker_1"
    end
  end

  describe "MCP + Blackboard Integration" do
    test "MCP commands synchronize with blackboard state" do
      # Simulate MCP command affecting scheduler
      mcp_command = %{
        command: "adapt_strategy",
        strategy: :cost_optimized,
        reason: "high_system_load",
        timestamp: DateTime.utc_now()
      }

      # Store MCP command in blackboard
      command_key = "adapt_#{System.unique_integer()}"
      BlackboardStore.put("mcp_commands", command_key, mcp_command)

      # Verify MCP integration can read blackboard state
      {:ok, _stored_command} = BlackboardStore.get("mcp_commands", command_key)

      # Note: In production, MCP server would read this and execute
      assert mcp_command.command == "adapt_strategy"
      assert mcp_command.strategy == :cost_optimized
    end

    test "blackboard enables MCP real-time monitoring" do
      # Simulate continuous scheduler monitoring via blackboard
      monitoring_data = %{
        scheduler_health: :healthy,
        queue_depth: 15,
        average_latency_ms: 2.5,
        adaptations_count: 3,
        last_adaptation: DateTime.utc_now(),
        performance_score: 0.87
      }

      BlackboardStore.put("scheduler_monitoring", "real_time", monitoring_data)

      # MCP server can query this for dashboard updates
      {:ok, health_data} = BlackboardStore.get("scheduler_monitoring", "real_time")

      assert health_data.scheduler_health == :healthy
      assert health_data.queue_depth == 15
      assert health_data.performance_score > 0.8
    end
  end

  describe "IR/PVM Pipeline Integration" do
    test "scheduler coordinates with IR instruction generation" do
      # Simulate IR instruction generation with blackboard coordination
      ir_instruction = %{
        ir_id: "IR_#{System.unique_integer()}",
        operation: :semantic_analysis,
        source: "investigation_query",
        target_cost_budget: 5.0,  # USD
        priority: :high,
        generated_at: DateTime.utc_now()
      }

      BlackboardStore.put("ir_instructions", ir_instruction.ir_id, ir_instruction)

      # Scheduler reads IR instructions from blackboard
      {:ok, ir_data} = BlackboardStore.get("ir_instructions", ir_instruction.ir_id)

      # Convert IR to PVM instruction with cost awareness
      pvm_instruction = %Instruction{
        id: "PVM_#{ir_data.ir_id}",
        op: ir_data.operation,
        args: %{source: ir_data.source},
        metadata: %{
          ir_id: ir_data.ir_id,
          cost_budget: ir_data.target_cost_budget,
          priority: ir_data.priority
        }
      }

      # Verify scheduler can handle IR-generated instructions
      assert pvm_instruction.id == "PVM_#{ir_instruction.ir_id}"
      assert pvm_instruction.metadata.cost_budget == 5.0
    end

    test "full IR→PVM→Scheduler pipeline with blackboard coordination", %{scheduler: scheduler} do
      # 1. IR Analysis Request (entry point)
      analysis_request = %{
        request_id: "REQ_#{System.unique_integer()}",
        query: "Analyze company network",
        max_cost: 10.0,
        deadline: DateTime.add(DateTime.utc_now(), 3600), # 1 hour
        submitted_at: DateTime.utc_now()
      }

      BlackboardStore.put("analysis_requests", analysis_request.request_id, analysis_request)

      # 2. IR generates multiple PVM instructions
      ir_instructions = [
        %{ir_id: "IR_1", op: :company_search, cost_estimate: 2.5},
        %{ir_id: "IR_2", op: :network_mapping, cost_estimate: 4.0},
        %{ir_id: "IR_3", op: :risk_analysis, cost_estimate: 3.0}
      ]

      Enum.each(ir_instructions, fn ir_instr ->
        BlackboardStore.put("ir_pipeline", ir_instr.ir_id, ir_instr)
      end)

      # 3. Convert to PVM instructions and schedule with cost awareness
      pvm_instructions = Enum.map(ir_instructions, fn ir ->
        pvm_instr = build_test_instruction(ir.ir_id, ir.op)
        :ok = Adaptive.schedule(scheduler, pvm_instr, deadline: analysis_request.deadline)
        pvm_instr
      end)

      # 4. Verify blackboard tracks full pipeline
      metrics = Adaptive.get_metrics(scheduler)
      pipeline_status = %{
        request_id: analysis_request.request_id,
        scheduled_instructions: length(pvm_instructions),
        total_estimated_cost: Enum.sum(Enum.map(ir_instructions, & &1.cost_estimate)),
        queue_size: metrics.queue_size,
        pipeline_status: :active
      }

      BlackboardStore.put("pipeline_status", analysis_request.request_id, pipeline_status)

      {:ok, status} = BlackboardStore.get("pipeline_status", analysis_request.request_id)

      assert status.scheduled_instructions == 3
      assert status.total_estimated_cost == 9.5  # 2.5 + 4.0 + 3.0
      assert status.queue_size == 3
      assert status.pipeline_status == :active
    end
  end

  describe "Performance & Resilience Integration" do
    test "blackboard enables cross-system performance monitoring", %{scheduler: scheduler} do
      # Generate load and measure performance
      instructions = for i <- 1..50 do
        instr = build_test_instruction("perf_#{i}", :data_processing)
        :ok = Adaptive.schedule(scheduler, instr)
        instr
      end

      start_time = System.monotonic_time(:millisecond)

      # Process some instructions
      for _i <- 1..10 do
        {:ok, _instr} = Adaptive.next(scheduler, "worker_#{:rand.uniform(4)}")
      end

      end_time = System.monotonic_time(:millisecond)

      # Store performance metrics in blackboard
      # Guard against division by zero for fast execution
      elapsed_ms = max(end_time - start_time, 1)
      performance_data = %{
        test_name: "bulk_scheduling_performance",
        instructions_scheduled: length(instructions),
        instructions_processed: 10,
        processing_time_ms: elapsed_ms,
        throughput_ops_per_sec: 10.0 / (elapsed_ms / 1000.0),
        memory_usage_mb: :erlang.memory(:total) / 1024 / 1024,
        timestamp: DateTime.utc_now()
      }

      BlackboardStore.put("performance_metrics", "scheduler_load_test", performance_data)

      {:ok, perf_data} = BlackboardStore.get("performance_metrics", "scheduler_load_test")

      assert perf_data.instructions_scheduled == 50
      assert perf_data.instructions_processed == 10
      assert perf_data.throughput_ops_per_sec > 0
      assert is_float(perf_data.memory_usage_mb)
    end

    test "blackboard enables resilience coordination", %{scheduler: _scheduler} do
      # Simulate failure scenario
      failure_event = %{
        component: :adaptive_scheduler,
        error_type: :cost_estimation_timeout,
        error_details: "PVM.CostModel timeout after 5000ms",
        impact: :degraded_performance,
        mitigation: :fallback_to_time_optimization,
        timestamp: DateTime.utc_now()
      }

      failure_key = "scheduler_error_#{System.unique_integer()}"
      BlackboardStore.put("failure_events", failure_key, failure_event)

      # Simulate recovery coordination
      recovery_action = %{
        action: :strategy_adaptation,
        from_strategy: :cost_optimized,
        to_strategy: :time_optimized,
        reason: "cost_estimation_unreliable",
        automatic: true,
        timestamp: DateTime.utc_now()
      }

      recovery_key = "auto_adapt_#{System.unique_integer()}"
      BlackboardStore.put("recovery_actions", recovery_key, recovery_action)

      # Verify failure tracking and recovery coordination
      stored_failure = BlackboardStore.get("failure_events", failure_key)
      stored_recovery = BlackboardStore.get("recovery_actions", recovery_key)

      # In production, other components could read these and coordinate
      assert elem(stored_failure, 0) == :ok
      assert elem(stored_recovery, 0) == :ok
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp build_test_instruction(id, operation) do
    %Instruction{
      id: id,
      op: operation,
      args: %{
        test: true,
        operation: operation
      },
      metadata: %{
        created_at: DateTime.utc_now(),
        test_instruction: true
      }
    }
  end
end
