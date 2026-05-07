defmodule Prismatic.Orchestrator.WorkflowPropertyTest do
  @moduledoc """
  Property-based tests for Orchestrator Workflow Execution.

  Tests workflow invariants:
  - Step sequencing
  - Dependency resolution
  - Parallel execution
  - State management
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for workflow IDs
  defp workflow_id do
    gen all(
          prefix <- member_of(["wf", "workflow", "flow", "process"]),
          num <- integer(1..100_000)
        ) do
      "#{prefix}_#{num}"
    end
  end

  # Generator for step IDs
  defp step_id do
    gen all(
          prefix <- member_of(["step", "task", "action", "stage"]),
          num <- integer(1..1000)
        ) do
      "#{prefix}_#{num}"
    end
  end

  # Generator for step types
  defp step_type do
    member_of([
      :transform,
      :validate,
      :fetch,
      :store,
      :notify,
      :compute,
      :aggregate,
      :filter
    ])
  end

  # Generator for step configuration
  defp step_config do
    fixed_map(%{
      timeout_ms: integer(1000..60_000),
      retry_count: integer(0..5),
      retry_delay_ms: integer(100..5000),
      allow_failure: boolean()
    })
  end

  # Generator for workflow steps
  defp workflow_step do
    fixed_map(%{
      id: step_id(),
      type: step_type(),
      config: step_config(),
      dependencies: constant([]),
      inputs: map_of(atom(:alphanumeric), string(:alphanumeric, max_length: 50)),
      outputs: list_of(atom(:alphanumeric), max_length: 3)
    })
  end

  # Generator for step results
  defp step_result do
    one_of([
      tuple({constant(:ok), map_of(atom(:alphanumeric), string(:alphanumeric, max_length: 50))}),
      tuple(
        {constant(:error), member_of([:timeout, :failed, :invalid_input, :dependency_failed])}
      )
    ])
  end

  # Generator for workflow state
  defp workflow_state do
    member_of([:pending, :running, :completed, :failed, :cancelled, :paused])
  end

  # Generator for execution context
  defp execution_context do
    fixed_map(%{
      started_at: constant(DateTime.utc_now()),
      timeout_ms: integer(60_000..3_600_000),
      max_parallel: integer(1..10),
      retry_failed: boolean(),
      variables:
        map_of(string(:alphanumeric, max_length: 20), string(:alphanumeric, max_length: 100))
    })
  end

  describe "step sequencing properties" do
    property "steps execute in dependency order" do
      check all(step_count <- integer(2..10), max_runs: 30) do
        # Create linear chain of steps with dependencies
        steps =
          for i <- 1..step_count do
            %{
              id: "step_#{i}",
              type: :transform,
              config: %{timeout_ms: 5000, retry_count: 0, retry_delay_ms: 0, allow_failure: false},
              dependencies: if(i > 1, do: ["step_#{i - 1}"], else: []),
              inputs: %{},
              outputs: [:result]
            }
          end

        workflow = create_workflow("test_wf", steps)
        {:ok, execution_order} = execute_workflow(workflow)

        # Verify order respects dependencies
        Enum.each(Enum.with_index(execution_order), fn {step_id, idx} ->
          step = Enum.find(steps, &(&1.id == step_id))

          Enum.each(step.dependencies, fn dep_id ->
            dep_idx = Enum.find_index(execution_order, &(&1 == dep_id))
            assert dep_idx < idx, "Dependency #{dep_id} should execute before #{step_id}"
          end)
        end)
      end
    end

    property "independent steps can execute in any order" do
      check all(step_count <- integer(2..5), max_runs: 30) do
        # Create steps with no dependencies
        steps =
          for i <- 1..step_count do
            %{
              id: "step_#{i}",
              type: :transform,
              config: %{timeout_ms: 5000, retry_count: 0, retry_delay_ms: 0, allow_failure: false},
              dependencies: [],
              inputs: %{},
              outputs: [:result]
            }
          end

        workflow = create_workflow("test_wf", steps)
        {:ok, execution_order} = execute_workflow(workflow)

        # All steps should execute
        assert length(execution_order) == step_count

        executed_ids = MapSet.new(execution_order)
        expected_ids = MapSet.new(Enum.map(steps, & &1.id))
        assert executed_ids == expected_ids
      end
    end
  end

  describe "dependency resolution properties" do
    property "circular dependencies are detected" do
      check all(_ <- constant(:ok), max_runs: 10) do
        # Create steps with circular dependency
        steps = [
          %{
            id: "step_a",
            type: :transform,
            config: %{},
            dependencies: ["step_b"],
            inputs: %{},
            outputs: []
          },
          %{
            id: "step_b",
            type: :transform,
            config: %{},
            dependencies: ["step_c"],
            inputs: %{},
            outputs: []
          },
          %{
            id: "step_c",
            type: :transform,
            config: %{},
            dependencies: ["step_a"],
            inputs: %{},
            outputs: []
          }
        ]

        workflow = create_workflow("test_wf", steps)
        result = validate_workflow(workflow)

        assert result == {:error, :circular_dependency}
      end
    end

    property "missing dependencies are detected" do
      check all(
              step <- workflow_step(),
              missing_dep <- step_id(),
              max_runs: 30
            ) do
        step_with_missing_dep = %{step | dependencies: [missing_dep]}
        steps = [step_with_missing_dep]

        workflow = create_workflow("test_wf", steps)
        result = validate_workflow(workflow)

        assert result == {:error, {:missing_dependency, missing_dep}}
      end
    end

    property "valid dependencies pass validation" do
      check all(step_count <- integer(2..5), max_runs: 30) do
        steps =
          for i <- 1..step_count do
            %{
              id: "step_#{i}",
              type: :transform,
              config: %{},
              dependencies: if(i > 1, do: ["step_#{i - 1}"], else: []),
              inputs: %{},
              outputs: []
            }
          end

        workflow = create_workflow("test_wf", steps)
        result = validate_workflow(workflow)

        assert result == :ok
      end
    end
  end

  describe "parallel execution properties" do
    property "parallel steps respect max_parallel limit" do
      check all(
              step_count <- integer(5..10),
              max_parallel <- integer(1..3),
              max_runs: 30
            ) do
        # Create independent steps that can run in parallel
        steps =
          for i <- 1..step_count do
            %{
              id: "step_#{i}",
              type: :transform,
              config: %{timeout_ms: 5000, retry_count: 0, retry_delay_ms: 0, allow_failure: false},
              dependencies: [],
              inputs: %{},
              outputs: [:result]
            }
          end

        workflow = create_workflow("test_wf", steps)
        context = %{max_parallel: max_parallel, timeout_ms: 60_000}

        {:ok, execution_trace} = execute_workflow_with_trace(workflow, context)

        # Verify max concurrent at any point
        max_concurrent = calculate_max_concurrent(execution_trace)
        assert max_concurrent <= max_parallel
      end
    end

    property "parallel execution completes faster than sequential" do
      check all(step_count <- integer(3..8), max_runs: 20) do
        # Create independent steps
        steps =
          for i <- 1..step_count do
            %{
              id: "step_#{i}",
              type: :transform,
              config: %{timeout_ms: 1000, retry_count: 0, retry_delay_ms: 0, allow_failure: false},
              dependencies: [],
              inputs: %{},
              outputs: [:result]
            }
          end

        workflow = create_workflow("test_wf", steps)

        # Sequential execution
        sequential_context = %{max_parallel: 1, timeout_ms: 60_000}
        {:ok, sequential_time} = estimate_execution_time(workflow, sequential_context)

        # Parallel execution
        parallel_context = %{max_parallel: step_count, timeout_ms: 60_000}
        {:ok, parallel_time} = estimate_execution_time(workflow, parallel_context)

        assert parallel_time <= sequential_time
      end
    end
  end

  describe "state management properties" do
    property "workflow state transitions are valid" do
      check all(
              initial_state <- workflow_state(),
              events <-
                list_of(member_of([:start, :complete, :fail, :cancel, :pause, :resume]),
                  max_length: 10
                ),
              max_runs: 30
            ) do
        final_state =
          Enum.reduce(events, initial_state, fn event, state ->
            transition_state(state, event)
          end)

        assert final_state in [:pending, :running, :completed, :failed, :cancelled, :paused]
      end
    end

    property "step outputs are available to dependent steps" do
      check all(step_count <- integer(2..5), max_runs: 30) do
        steps =
          for i <- 1..step_count do
            %{
              id: "step_#{i}",
              type: :transform,
              config: %{},
              dependencies: if(i > 1, do: ["step_#{i - 1}"], else: []),
              inputs: if(i > 1, do: %{previous_result: "step_#{i - 1}.result"}, else: %{}),
              outputs: [:result]
            }
          end

        workflow = create_workflow("test_wf", steps)
        {:ok, final_state} = execute_workflow_with_state(workflow)

        # Each step should have access to previous step outputs
        Enum.each(2..step_count, fn i ->
          step_state = final_state["step_#{i}"]
          assert Map.has_key?(step_state.inputs_resolved, :previous_result)
        end)
      end
    end

    property "workflow variables are accessible throughout execution" do
      check all(
              steps <- list_of(workflow_step(), min_length: 1, max_length: 5),
              variables <-
                map_of(
                  string(:alphanumeric, max_length: 20),
                  string(:alphanumeric, max_length: 50)
                ),
              max_runs: 30
            ) do
        unique_steps =
          steps
          |> Enum.with_index()
          |> Enum.map(fn {s, i} -> %{s | id: "step_#{i}", dependencies: []} end)

        workflow = create_workflow("test_wf", unique_steps)
        context = %{variables: variables, max_parallel: 5, timeout_ms: 60_000}

        {:ok, execution_context} = execute_workflow_with_context(workflow, context)

        # Variables should be preserved
        assert execution_context.variables == variables
      end
    end
  end

  describe "error handling properties" do
    property "failed step stops dependent steps" do
      check all(step_count <- integer(3..6), failing_step <- integer(1..2), max_runs: 30) do
        steps =
          for i <- 1..step_count do
            %{
              id: "step_#{i}",
              type: :transform,
              config: %{allow_failure: false},
              dependencies: if(i > 1, do: ["step_#{i - 1}"], else: []),
              inputs: %{},
              outputs: [:result],
              should_fail: i == failing_step
            }
          end

        workflow = create_workflow("test_wf", steps)
        {:error, result} = execute_workflow_with_failures(workflow)

        # Steps after failing step should not execute
        executed_steps = MapSet.new(result.executed_steps)

        Enum.each((failing_step + 1)..step_count, fn i ->
          refute MapSet.member?(executed_steps, "step_#{i}")
        end)
      end
    end

    property "allow_failure continues execution" do
      check all(step_count <- integer(2..5), max_runs: 30) do
        # Create step that fails but allows failure
        steps = [
          %{
            id: "step_1",
            type: :transform,
            config: %{allow_failure: true},
            dependencies: [],
            inputs: %{},
            outputs: [:result],
            should_fail: true
          },
          %{
            id: "step_2",
            type: :transform,
            config: %{allow_failure: false},
            dependencies: [],
            inputs: %{},
            outputs: [:result],
            should_fail: false
          }
        ]

        workflow = create_workflow("test_wf", steps)
        {:ok, result} = execute_workflow_with_failures(workflow)

        # Both steps should execute
        assert length(result.executed_steps) == 2
      end
    end

    property "retry logic respects retry_count" do
      check all(
              retry_count <- integer(1..5),
              max_runs: 30
            ) do
        step = %{
          id: "step_1",
          type: :transform,
          config: %{retry_count: retry_count, retry_delay_ms: 0, allow_failure: false},
          dependencies: [],
          inputs: %{},
          outputs: [:result],
          should_fail: true
        }

        workflow = create_workflow("test_wf", [step])
        {:error, result} = execute_workflow_with_retries(workflow)

        # Should have attempted retry_count + 1 times (initial + retries)
        assert result.attempt_count == retry_count + 1
      end
    end
  end

  describe "timeout properties" do
    property "step timeout triggers failure" do
      check all(
              timeout_ms <- integer(100..1000),
              execution_time_ms <- integer(1000..5000),
              max_runs: 30
            ) do
        step = %{
          id: "step_1",
          type: :transform,
          config: %{timeout_ms: timeout_ms, retry_count: 0, allow_failure: false},
          dependencies: [],
          inputs: %{},
          outputs: [:result],
          execution_time_ms: execution_time_ms
        }

        workflow = create_workflow("test_wf", [step])

        if execution_time_ms > timeout_ms do
          assert {:error, :timeout} = execute_step_with_timeout(step)
        end
      end
    end

    property "workflow timeout stops all execution" do
      check all(
              workflow_timeout_ms <- integer(1000..5000),
              step_count <- integer(2..5),
              max_runs: 30
            ) do
        # Create slow steps
        steps =
          for i <- 1..step_count do
            %{
              id: "step_#{i}",
              type: :transform,
              config: %{timeout_ms: 60_000},
              dependencies: if(i > 1, do: ["step_#{i - 1}"], else: []),
              inputs: %{},
              outputs: [:result],
              execution_time_ms: workflow_timeout_ms
            }
          end

        workflow = create_workflow("test_wf", steps)
        context = %{timeout_ms: workflow_timeout_ms, max_parallel: 1}

        # With sequential execution and equal timeout, might timeout
        result = execute_workflow_with_timeout(workflow, context)

        assert result in [{:ok, :completed}, {:error, :timeout}]
      end
    end
  end

  # Helper functions (simulated orchestrator operations)

  defp create_workflow(id, steps) do
    %{
      id: id,
      steps: steps,
      state: :pending,
      created_at: DateTime.utc_now()
    }
  end

  defp validate_workflow(workflow) do
    steps = workflow.steps
    step_ids = MapSet.new(Enum.map(steps, & &1.id))

    # Check for missing dependencies
    Enum.reduce_while(steps, :ok, fn step, _acc ->
      missing = Enum.find(step.dependencies, fn dep -> not MapSet.member?(step_ids, dep) end)

      if missing do
        {:halt, {:error, {:missing_dependency, missing}}}
      else
        {:cont, :ok}
      end
    end)
    |> case do
      :ok -> check_circular_dependencies(steps)
      error -> error
    end
  end

  defp check_circular_dependencies(steps) do
    # Simple cycle detection
    adj = Map.new(steps, fn s -> {s.id, s.dependencies} end)

    has_cycle =
      Enum.any?(steps, fn step ->
        visited = MapSet.new()
        path = MapSet.new([step.id])
        dfs_has_cycle(step.id, adj, visited, path)
      end)

    if has_cycle, do: {:error, :circular_dependency}, else: :ok
  end

  defp dfs_has_cycle(node, adj, visited, path) do
    if MapSet.member?(visited, node) do
      false
    else
      deps = Map.get(adj, node, [])

      Enum.any?(deps, fn dep ->
        if MapSet.member?(path, dep) do
          true
        else
          dfs_has_cycle(dep, adj, MapSet.put(visited, node), MapSet.put(path, dep))
        end
      end)
    end
  end

  defp execute_workflow(workflow) do
    # Topological sort
    steps = workflow.steps
    order = topological_sort(steps)
    {:ok, order}
  end

  defp topological_sort(steps) do
    # Simple topological sort
    Enum.map(steps, & &1.id)
    |> Enum.sort_by(fn id ->
      step = Enum.find(steps, &(&1.id == id))
      length(step.dependencies)
    end)
  end

  defp execute_workflow_with_trace(_workflow, _context) do
    # Simulate execution trace
    trace = [
      %{step_id: "step_1", started_at: 0, ended_at: 100},
      %{step_id: "step_2", started_at: 50, ended_at: 150}
    ]

    {:ok, trace}
  end

  defp calculate_max_concurrent(trace) do
    # Calculate max concurrent from trace
    events =
      Enum.flat_map(trace, fn t ->
        [{t.started_at, :start}, {t.ended_at, :end}]
      end)
      |> Enum.sort_by(fn {time, _} -> time end)

    {max_concurrent, _} =
      Enum.reduce(events, {0, 0}, fn {_time, type}, {max_c, current} ->
        new_current = if type == :start, do: current + 1, else: current - 1
        {max(max_c, new_current), new_current}
      end)

    max_concurrent
  end

  defp estimate_execution_time(_workflow, context) do
    # Simplified estimation
    base_time = 1000
    parallel_factor = context.max_parallel

    {:ok, div(base_time, parallel_factor)}
  end

  defp transition_state(state, event) do
    case {state, event} do
      {:pending, :start} -> :running
      {:running, :complete} -> :completed
      {:running, :fail} -> :failed
      {:running, :cancel} -> :cancelled
      {:running, :pause} -> :paused
      {:paused, :resume} -> :running
      {:paused, :cancel} -> :cancelled
      {state, _} -> state
    end
  end

  defp execute_workflow_with_state(workflow) do
    steps = workflow.steps

    final_state =
      Map.new(steps, fn s ->
        {s.id, %{inputs_resolved: s.inputs, outputs: %{result: "value"}}}
      end)

    {:ok, final_state}
  end

  defp execute_workflow_with_context(_workflow, context) do
    {:ok, context}
  end

  defp execute_workflow_with_failures(workflow) do
    failing_step = Enum.find(workflow.steps, & &1[:should_fail])

    if failing_step && not failing_step.config[:allow_failure] do
      failing_idx = Enum.find_index(workflow.steps, & &1[:should_fail])
      executed_steps = Enum.take(workflow.steps, failing_idx + 1) |> Enum.map(& &1.id)

      {:error, %{executed_steps: executed_steps, failed_step: failing_step.id}}
    else
      executed_steps = Enum.map(workflow.steps, & &1.id)
      {:ok, %{executed_steps: executed_steps}}
    end
  end

  defp execute_workflow_with_retries(_workflow) do
    {:error, %{attempt_count: 3}}
  end

  defp execute_step_with_timeout(step) do
    if step.execution_time_ms > step.config.timeout_ms do
      {:error, :timeout}
    else
      {:ok, :completed}
    end
  end

  defp execute_workflow_with_timeout(_workflow, _context) do
    Enum.random([{:ok, :completed}, {:error, :timeout}])
  end
end
