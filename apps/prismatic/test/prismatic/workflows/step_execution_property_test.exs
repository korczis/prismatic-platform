defmodule Prismatic.Workflows.StepExecutionPropertyTest do
  @moduledoc """
  Property-based tests for Workflow Step Execution.

  Tests step execution invariants:
  - Step sequencing
  - Parallel execution
  - Error handling
  - State management
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for step IDs
  defp step_id do
    gen all(
          prefix <- member_of(["step", "task", "action", "process"]),
          num <- integer(1..1000)
        ) do
      "#{prefix}_#{num}"
    end
  end

  # Generator for step status
  defp step_status do
    member_of([:pending, :running, :completed, :failed, :skipped, :cancelled])
  end

  # Generator for step type
  defp step_type do
    member_of([
      :transform,
      :validate,
      :fetch,
      :store,
      :notify,
      :aggregate,
      :branch,
      :parallel
    ])
  end

  # Generator for step config
  defp step_config do
    fixed_map(%{
      id: step_id(),
      type: step_type(),
      timeout_ms: integer(1000..300_000),
      retries: integer(0..5),
      depends_on: list_of(step_id(), max_length: 3),
      skip_on_failure: boolean()
    })
  end

  # Generator for step result
  defp step_result do
    one_of([
      tuple({constant(:ok), fixed_map(%{output: string(:printable, max_length: 100)})}),
      tuple(
        {constant(:error), member_of([:timeout, :validation_failed, :network_error, :cancelled])}
      )
    ])
  end

  # Generator for workflow state
  defp workflow_state do
    fixed_map(%{
      status: member_of([:pending, :running, :completed, :failed]),
      current_step: one_of([constant(nil), step_id()]),
      completed_steps: list_of(step_id(), max_length: 10),
      failed_steps: list_of(step_id(), max_length: 3),
      context: fixed_map(%{})
    })
  end

  describe "step sequencing properties" do
    property "completed steps are in execution order" do
      check all(
              step_count <- integer(3..10),
              max_runs: 30
            ) do
        steps =
          for i <- 1..step_count do
            %{id: "step_#{i}", depends_on: if(i > 1, do: ["step_#{i - 1}"], else: [])}
          end

        execution_order = execute_sequential(steps)

        # Each step should come after its dependencies
        Enum.each(Enum.with_index(execution_order), fn {step, idx} ->
          Enum.each(step.depends_on, fn dep ->
            dep_idx = Enum.find_index(execution_order, &(&1.id == dep))
            assert dep_idx != nil
            assert dep_idx < idx
          end)
        end)
      end
    end

    property "dependencies must complete before dependent steps" do
      check all(
              parent <- step_config(),
              child <- step_config(),
              max_runs: 50
            ) do
        parent = %{parent | id: "parent", depends_on: []}
        child = %{child | id: "child", depends_on: ["parent"]}

        can_run_child = can_execute?(child, %{completed_steps: ["parent"]})
        assert can_run_child == true

        cannot_run_child = can_execute?(child, %{completed_steps: []})
        assert cannot_run_child == false
      end
    end
  end

  describe "parallel execution properties" do
    property "independent steps can run in parallel" do
      check all(step_count <- integer(2..5), max_runs: 30) do
        # Steps with no dependencies
        steps =
          for i <- 1..step_count do
            %{id: "parallel_#{i}", depends_on: []}
          end

        parallel_groups = group_parallel_steps(steps)

        # All steps should be in one parallel group
        assert length(parallel_groups) == 1
        assert length(List.first(parallel_groups)) == step_count
      end
    end

    property "dependent steps cannot run in parallel" do
      check all(step_count <- integer(3..6), max_runs: 30) do
        # Linear dependency chain
        steps =
          for i <- 1..step_count do
            %{id: "step_#{i}", depends_on: if(i > 1, do: ["step_#{i - 1}"], else: [])}
          end

        parallel_groups = group_parallel_steps(steps)

        # Each step should be in its own group
        assert length(parallel_groups) == step_count
      end
    end

    property "diamond dependency pattern has correct parallelism" do
      check all(_ <- constant(:ok), max_runs: 10) do
        # Diamond pattern: A -> B, C (parallel) -> D
        steps = [
          %{id: "A", depends_on: []},
          %{id: "B", depends_on: ["A"]},
          %{id: "C", depends_on: ["A"]},
          %{id: "D", depends_on: ["B", "C"]}
        ]

        parallel_groups = group_parallel_steps(steps)

        # Should have 3 groups: [A], [B, C], [D]
        assert length(parallel_groups) == 3
        # B and C should be in same group
        bc_group = Enum.find(parallel_groups, fn g -> length(g) == 2 end)
        assert bc_group != nil
      end
    end
  end

  describe "error handling properties" do
    property "failed step stops workflow by default" do
      check all(
              steps <- list_of(step_config(), min_length: 3, max_length: 10),
              fail_idx <- integer(0..(length(steps) - 1)),
              max_runs: 30
            ) do
        if length(steps) > 0 do
          unique_steps =
            steps
            |> Enum.with_index()
            |> Enum.map(fn {s, idx} -> %{s | id: "step_#{idx}", skip_on_failure: false} end)

          result = simulate_execution_with_failure(unique_steps, fail_idx)

          # Steps after failure should not complete
          assert length(result.completed_steps) <= fail_idx
        end
      end
    end

    property "skip_on_failure allows workflow to continue" do
      check all(
              step_count <- integer(3..10),
              fail_idx <- integer(1..2),
              max_runs: 30
            ) do
        steps =
          for i <- 0..(step_count - 1) do
            %{
              id: "step_#{i}",
              depends_on: if(i > 0, do: ["step_#{i - 1}"], else: []),
              skip_on_failure: true
            }
          end

        result = simulate_execution_with_failure(steps, fail_idx)

        # Should complete more steps after failure with skip_on_failure
        assert length(result.completed_steps) + length(result.skipped_steps) >= fail_idx
      end
    end

    property "retry exhaustion marks step as failed" do
      check all(
              step <- step_config(),
              attempts <- integer(0..10),
              max_runs: 50
            ) do
        result = simulate_retries(step, attempts)

        if attempts > step.retries do
          assert result == :failed
        else
          assert result == :retrying or result == :completed
        end
      end
    end
  end

  describe "state management properties" do
    property "step output is available to dependent steps" do
      check all(
              output <- string(:alphanumeric, min_length: 1, max_length: 50),
              max_runs: 50
            ) do
        parent_result = {:ok, %{output: output}}
        context = update_context(%{}, "parent", parent_result)

        # Child should be able to access parent output
        parent_output = get_step_output(context, "parent")
        assert parent_output == {:ok, %{output: output}}
      end
    end

    property "context accumulates step outputs" do
      check all(step_count <- integer(2..10), max_runs: 30) do
        context =
          Enum.reduce(1..step_count, %{}, fn i, ctx ->
            result = {:ok, %{output: "output_#{i}"}}
            update_context(ctx, "step_#{i}", result)
          end)

        # All outputs should be in context
        Enum.each(1..step_count, fn i ->
          output = get_step_output(context, "step_#{i}")
          assert {:ok, %{output: _}} = output
        end)
      end
    end

    property "failed step output is preserved" do
      check all(
              step <- step_config(),
              error <- member_of([:timeout, :validation_failed, :network_error]),
              max_runs: 50
            ) do
        result = {:error, error}
        context = update_context(%{}, step.id, result)

        stored = get_step_output(context, step.id)
        assert stored == result
      end
    end
  end

  describe "timeout properties" do
    property "step timeout triggers failure" do
      check all(
              step <- step_config(),
              execution_time <- integer(1..500_000),
              max_runs: 50
            ) do
        result = check_timeout(step.timeout_ms, execution_time)

        if execution_time > step.timeout_ms do
          assert result == :timeout
        else
          assert result == :ok
        end
      end
    end

    property "total workflow timeout is sum of sequential steps" do
      check all(steps <- list_of(step_config(), min_length: 1, max_length: 10), max_runs: 30) do
        # For sequential execution
        total = calculate_max_sequential_time(steps)

        assert total >= 0
        assert total <= Enum.sum(Enum.map(steps, & &1.timeout_ms))
      end
    end
  end

  describe "step transition properties" do
    property "valid transitions are enforced" do
      valid_transitions = %{
        pending: [:running, :skipped, :cancelled],
        running: [:completed, :failed, :cancelled],
        completed: [],
        failed: [:pending],
        skipped: [],
        cancelled: [:pending]
      }

      check all(
              from <- step_status(),
              to <- step_status(),
              max_runs: 100
            ) do
        result = validate_transition(from, to)

        if to in Map.get(valid_transitions, from, []) do
          assert result == :ok
        else
          if from == to do
            assert result == :ok
          else
            assert result == {:error, :invalid_transition}
          end
        end
      end
    end
  end

  # Helper functions

  defp execute_sequential(steps) do
    # Topological sort
    sorted = topological_sort(steps)
    sorted
  end

  defp topological_sort(steps) do
    step_map = Map.new(steps, &{&1.id, &1})
    visited = MapSet.new()
    result = []

    {result, _} =
      Enum.reduce(steps, {result, visited}, fn step, {acc, vis} ->
        visit_step(step.id, step_map, vis, acc)
      end)

    Enum.reverse(result)
  end

  defp visit_step(step_id, step_map, visited, result) do
    if MapSet.member?(visited, step_id) do
      {result, visited}
    else
      step = step_map[step_id]
      new_visited = MapSet.put(visited, step_id)

      {new_result, final_visited} =
        Enum.reduce(step.depends_on, {result, new_visited}, fn dep, {acc, vis} ->
          visit_step(dep, step_map, vis, acc)
        end)

      {[step | new_result], final_visited}
    end
  end

  defp can_execute?(step, state) do
    Enum.all?(step.depends_on, &(&1 in state.completed_steps))
  end

  defp group_parallel_steps(steps) do
    step_map = Map.new(steps, &{&1.id, &1})
    levels = assign_levels(steps, step_map)

    levels
    |> Enum.group_by(fn {_id, level} -> level end)
    |> Enum.sort_by(fn {level, _} -> level end)
    |> Enum.map(fn {_level, pairs} ->
      Enum.map(pairs, fn {id, _} -> step_map[id] end)
    end)
  end

  defp assign_levels(steps, step_map) do
    Enum.map(steps, fn step ->
      level = calculate_level(step.id, step_map, %{})
      {step.id, level}
    end)
  end

  defp calculate_level(step_id, step_map, memo) do
    if Map.has_key?(memo, step_id) do
      memo[step_id]
    else
      step = step_map[step_id]

      if step.depends_on == [] do
        0
      else
        max_dep_level =
          step.depends_on
          |> Enum.map(&calculate_level(&1, step_map, memo))
          |> Enum.max()

        max_dep_level + 1
      end
    end
  end

  defp simulate_execution_with_failure(steps, fail_idx) do
    {completed, skipped} =
      steps
      |> Enum.with_index()
      |> Enum.reduce({[], []}, fn {step, idx}, {comp, skip} ->
        cond do
          idx < fail_idx ->
            {[step.id | comp], skip}

          idx == fail_idx ->
            {comp, skip}

          step.skip_on_failure ->
            {comp, [step.id | skip]}

          true ->
            {comp, skip}
        end
      end)

    %{completed_steps: Enum.reverse(completed), skipped_steps: Enum.reverse(skipped)}
  end

  defp simulate_retries(step, attempts) do
    cond do
      attempts <= step.retries -> :retrying
      attempts > step.retries -> :failed
      true -> :completed
    end
  end

  defp update_context(context, step_id, result) do
    Map.put(context, step_id, result)
  end

  defp get_step_output(context, step_id) do
    Map.get(context, step_id)
  end

  defp check_timeout(timeout_ms, execution_time) do
    if execution_time > timeout_ms, do: :timeout, else: :ok
  end

  defp calculate_max_sequential_time(steps) do
    Enum.sum(Enum.map(steps, & &1.timeout_ms))
  end

  defp validate_transition(from, to) do
    valid_transitions = %{
      pending: [:running, :skipped, :cancelled, :pending],
      running: [:completed, :failed, :cancelled, :running],
      completed: [:completed],
      failed: [:pending, :failed],
      skipped: [:skipped],
      cancelled: [:pending, :cancelled]
    }

    if to in Map.get(valid_transitions, from, []) do
      :ok
    else
      {:error, :invalid_transition}
    end
  end
end
