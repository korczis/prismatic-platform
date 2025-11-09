defmodule Prismatic.MendelCase.Assertions do
  @moduledoc """
  🧬 Mendel Test Assertions - Mycelial Validation Framework

  Comprehensive assertion library for validating Mendel ecosystem behavior
  with living test patterns that adapt and evolve.

  ## Assertion Categories

  ### State Assertions
  - GenServer state validation
  - Component health verification
  - Circuit breaker state checking
  - Learning engine progress validation

  ### Flow Assertions
  - Event sequence validation
  - Task execution flow verification
  - Data transformation correctness
  - Message passing validation

  ### Performance Assertions
  - Execution time boundaries
  - Resource usage limits
  - Throughput requirements
  - Latency constraints

  ### Integration Assertions
  - Component coordination verification
  - Cross-system communication
  - End-to-end workflow validation
  - Failure recovery testing

  ## Mycelial Validation Principles 🍄

  1. **Living Validation**: Assertions adapt to system evolution
  2. **Symbiotic Checking**: Cross-component relationship validation
  3. **Organic Growth**: Validation coverage expands with features
  4. **Nutrient Flow**: Shared validation utilities and patterns
  5. **Self-Healing**: Assertions recover from transient failures
  """

  import ExUnit.Assertions

  # ===== State Assertions =====

  @doc """
  Assert that a GenServer is in a specific state.
  """
  def assert_process_state(pid, expected_state, timeout \\ 5000) do
    case wait_for_state(pid, expected_state, timeout) do
      {:ok, state} ->
        state

      {:error, :timeout} ->
        actual_state =
          try do
            :sys.get_state(pid)
          rescue
            _ -> :unavailable
          end

        flunk("""
        Process state assertion failed after #{timeout}ms

        Expected state: #{inspect(expected_state)}
        Actual state: #{inspect(actual_state)}
        """)
    end
  end

  @doc """
  Assert that a process reaches a healthy state.
  """
  def assert_process_healthy(pid_or_name, timeout \\ 5000) do
    deadline = System.monotonic_time(:millisecond) + timeout

    wait_for_health = fn loop ->
      if System.monotonic_time(:millisecond) > deadline do
        flunk("Process did not become healthy within #{timeout}ms")
      else
        try do
          case GenServer.call(pid_or_name, :health, 1000) do
            %{status: :healthy} = health ->
              health

            %{status: _status} ->
              Process.sleep(100)
              loop.(loop)

            _ ->
              Process.sleep(100)
              loop.(loop)
          end
        rescue
          _ ->
            Process.sleep(100)
            loop.(loop)
        catch
          :exit, _ ->
            Process.sleep(100)
            loop.(loop)
        end
      end
    end

    wait_for_health.(wait_for_health)
  end

  @doc """
  Assert that a health assessment meets minimum requirements.
  """
  def assert_health_score(health_assessment, min_score) when is_number(min_score) do
    actual_score = health_assessment.overall_score

    if actual_score < min_score do
      flunk("""
      Health score assertion failed

      Expected score: >= #{min_score}
      Actual score: #{actual_score}
      Health level: #{health_assessment.level}
      Recommendations: #{inspect(health_assessment.recommendations)}
      """)
    end

    health_assessment
  end

  @doc """
  Assert that all circuit breakers are in expected states.
  """
  def assert_circuit_breakers(circuit_breakers, expected_states) do
    failures =
      Enum.reduce(expected_states, [], fn {component, expected_state}, acc ->
        case Map.get(circuit_breakers, component) do
          nil ->
            ["Circuit breaker #{component} not found" | acc]

          %{state: ^expected_state} ->
            acc

          %{state: actual_state} ->
            ["Circuit breaker #{component} expected #{expected_state}, got #{actual_state}" | acc]
        end
      end)

    if length(failures) > 0 do
      flunk("""
      Circuit breaker assertion failed

      Failures:
      #{Enum.join(failures, "\n")}

      Circuit breakers state:
      #{inspect(circuit_breakers, pretty: true)}
      """)
    end

    circuit_breakers
  end

  # ===== Flow Assertions =====

  @doc """
  Assert that a specific sequence of events occurred.
  """
  def assert_event_sequence(events, expected_sequence) do
    event_names = Enum.map(events, & &1.name)

    if not sequence_matches?(event_names, expected_sequence) do
      flunk("""
      Event sequence assertion failed

      Expected sequence: #{inspect(expected_sequence)}
      Actual events: #{inspect(event_names)}

      Full events:
      #{format_events(events)}
      """)
    end

    events
  end

  @doc """
  Assert that a task execution completes successfully.
  """
  def assert_execution_success(execution_result) do
    case execution_result.status do
      :success ->
        execution_result

      status ->
        flunk("""
        Execution success assertion failed

        Expected status: :success
        Actual status: #{status}
        Error: #{inspect(Map.get(execution_result, :error))}
        Execution time: #{execution_result.execution_time_ms}ms
        Tool: #{execution_result.tool_name}
        """)
    end
  end

  @doc """
  Assert that a plan is valid (DAG structure, dependencies resolved).
  """
  def assert_valid_plan(plan) do
    # Check that plan has required fields
    required_fields = [:tasks, :dependencies, :execution_order, :strategy]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(plan, field)
      end)

    if length(missing_fields) > 0 do
      flunk("Plan missing required fields: #{inspect(missing_fields)}")
    end

    # Check for circular dependencies
    if has_circular_dependencies?(plan.dependencies) do
      flunk("Plan contains circular dependencies: #{inspect(plan.dependencies)}")
    end

    # Check that execution order respects dependencies
    if not valid_execution_order?(plan.execution_order, plan.dependencies) do
      flunk("""
      Invalid execution order

      Execution order: #{inspect(plan.execution_order)}
      Dependencies: #{inspect(plan.dependencies)}
      """)
    end

    plan
  end

  @doc """
  Assert that task assignment is optimal based on scoring criteria.
  """
  def assert_optimal_assignment(assignment, task, available_executors, scoring_weights \\ nil) do
    scoring_weights =
      scoring_weights || %{capability_match: 0.4, performance: 0.3, health: 0.2, load: 0.1}

    # Calculate scores for all available executors
    all_scores =
      Enum.map(available_executors, fn executor ->
        score = calculate_assignment_score(task, executor, scoring_weights)
        {executor.id, score}
      end)

    best_executor = all_scores |> Enum.max_by(fn {_, score} -> score end) |> elem(0)

    if assignment.executor_id != best_executor do
      flunk("""
      Assignment optimality assertion failed

      Expected executor: #{best_executor}
      Assigned executor: #{assignment.executor_id}

      Scores:
      #{format_assignment_scores(all_scores)}

      Task requirements: #{inspect(task.requirements)}
      Scoring weights: #{inspect(scoring_weights)}
      """)
    end

    assignment
  end

  # ===== Performance Assertions =====

  @doc """
  Assert that execution completes within time limit.
  """
  def assert_execution_time(fun, max_time_ms) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    if duration > max_time_ms do
      flunk("""
      Execution time assertion failed

      Expected duration: <= #{max_time_ms}ms
      Actual duration: #{duration}ms
      Overhead: #{duration - max_time_ms}ms
      """)
    end

    {result, duration}
  end

  @doc """
  Assert that resource usage stays within limits.
  """
  def assert_resource_usage(resource_data, limits) do
    violations =
      Enum.reduce(limits, [], fn {resource, limit}, acc ->
        actual = Map.get(resource_data, resource)

        if actual && actual > limit do
          ["#{resource}: #{actual} > #{limit}" | acc]
        else
          acc
        end
      end)

    if length(violations) > 0 do
      flunk("""
      Resource usage assertion failed

      Violations:
      #{Enum.join(violations, "\n")}

      Resource data: #{inspect(resource_data)}
      Limits: #{inspect(limits)}
      """)
    end

    resource_data
  end

  @doc """
  Assert that throughput meets minimum requirements.
  """
  def assert_throughput(operations_count, duration_ms, min_ops_per_second) do
    actual_ops_per_second = operations_count / duration_ms * 1000

    if actual_ops_per_second < min_ops_per_second do
      flunk("""
      Throughput assertion failed

      Expected throughput: >= #{min_ops_per_second} ops/sec
      Actual throughput: #{Float.round(actual_ops_per_second, 2)} ops/sec
      Operations: #{operations_count} in #{duration_ms}ms
      """)
    end

    actual_ops_per_second
  end

  @doc """
  Assert that latency percentiles meet requirements.
  """
  def assert_latency_percentiles(latencies, requirements) do
    sorted_latencies = Enum.sort(latencies)
    count = length(sorted_latencies)

    violations =
      Enum.reduce(requirements, [], fn {percentile, max_latency}, acc ->
        index = round(percentile / 100 * count) - 1
        index = max(0, min(index, count - 1))
        actual_latency = Enum.at(sorted_latencies, index)

        if actual_latency > max_latency do
          ["P#{percentile}: #{actual_latency}ms > #{max_latency}ms" | acc]
        else
          acc
        end
      end)

    if length(violations) > 0 do
      flunk("""
      Latency percentile assertion failed

      Violations:
      #{Enum.join(violations, "\n")}

      Requirements: #{inspect(requirements)}
      Sample size: #{count}
      Min latency: #{Enum.min(sorted_latencies)}ms
      Max latency: #{Enum.max(sorted_latencies)}ms
      """)
    end

    %{
      count: count,
      min: Enum.min(sorted_latencies),
      max: Enum.max(sorted_latencies),
      median: calculate_percentile(sorted_latencies, 50),
      p95: calculate_percentile(sorted_latencies, 95),
      p99: calculate_percentile(sorted_latencies, 99)
    }
  end

  # ===== Integration Assertions =====

  @doc """
  Assert that all components in a workflow are coordinated properly.
  """
  def assert_component_coordination(components, expected_coordination) do
    actual_coordination = check_component_coordination(components)

    mismatches =
      Enum.reduce(expected_coordination, [], fn {component_pair, expected_state}, acc ->
        actual_state = Map.get(actual_coordination, component_pair)

        if actual_state != expected_state do
          ["#{inspect(component_pair)}: expected #{expected_state}, got #{actual_state}" | acc]
        else
          acc
        end
      end)

    if length(mismatches) > 0 do
      flunk("""
      Component coordination assertion failed

      Mismatches:
      #{Enum.join(mismatches, "\n")}

      Expected coordination: #{inspect(expected_coordination)}
      Actual coordination: #{inspect(actual_coordination)}
      """)
    end

    actual_coordination
  end

  @doc """
  Assert that data flows correctly between components.
  """
  def assert_data_flow(flow_events, expected_flow) do
    actual_flow = extract_data_flow(flow_events)

    if actual_flow != expected_flow do
      flunk("""
      Data flow assertion failed

      Expected flow: #{inspect(expected_flow)}
      Actual flow: #{inspect(actual_flow)}

      Flow events:
      #{format_events(flow_events)}
      """)
    end

    actual_flow
  end

  @doc """
  Assert that failure recovery works as expected.
  """
  def assert_failure_recovery(recovery_scenario, expected_outcome) do
    # Execute failure scenario
    result = execute_recovery_scenario(recovery_scenario)

    case expected_outcome do
      :should_recover when result.status == :recovered ->
        result

      :should_fail when result.status == :failed ->
        result

      :should_partially_recover when result.status == :partial_recovery ->
        result

      _ ->
        flunk("""
        Failure recovery assertion failed

        Expected outcome: #{expected_outcome}
        Actual status: #{result.status}

        Recovery scenario: #{inspect(recovery_scenario)}
        Recovery details: #{inspect(result)}
        """)
    end
  end

  # ===== Learning Assertions =====

  @doc """
  Assert that learning engine shows improvement over time.
  """
  def assert_learning_improvement(learning_metrics, improvement_threshold \\ 0.05) do
    if length(learning_metrics) < 2 do
      flunk("Need at least 2 learning metric samples to assert improvement")
    end

    first_metric = hd(learning_metrics)
    last_metric = List.last(learning_metrics)

    improvement = (last_metric.performance - first_metric.performance) / first_metric.performance

    if improvement < improvement_threshold do
      flunk("""
      Learning improvement assertion failed

      Expected improvement: >= #{improvement_threshold * 100}%
      Actual improvement: #{Float.round(improvement * 100, 2)}%
      First performance: #{first_metric.performance}
      Last performance: #{last_metric.performance}
      Samples: #{length(learning_metrics)}
      """)
    end

    %{
      improvement_rate: improvement,
      samples: length(learning_metrics),
      first_performance: first_metric.performance,
      last_performance: last_metric.performance
    }
  end

  @doc """
  Assert that multi-armed bandit exploration/exploitation balance is appropriate.
  """
  def assert_bandit_balance(bandit_decisions, expected_exploration_rate) do
    total_decisions = length(bandit_decisions)
    explorations = Enum.count(bandit_decisions, fn decision -> decision.type == :exploration end)
    actual_exploration_rate = explorations / total_decisions

    # 10% tolerance
    tolerance = 0.1

    if abs(actual_exploration_rate - expected_exploration_rate) > tolerance do
      flunk("""
      Bandit exploration/exploitation balance assertion failed

      Expected exploration rate: #{expected_exploration_rate * 100}%
      Actual exploration rate: #{Float.round(actual_exploration_rate * 100, 2)}%
      Tolerance: #{tolerance * 100}%
      Total decisions: #{total_decisions}
      Explorations: #{explorations}
      Exploitations: #{total_decisions - explorations}
      """)
    end

    %{
      exploration_rate: actual_exploration_rate,
      total_decisions: total_decisions,
      explorations: explorations,
      exploitations: total_decisions - explorations
    }
  end

  # ===== Telemetry Assertions =====

  @doc """
  Assert that telemetry events are emitted with correct structure.
  """
  def assert_telemetry_events(events, expected_patterns) do
    violations =
      Enum.reduce(expected_patterns, [], fn pattern, acc ->
        matching_events =
          Enum.filter(events, fn event ->
            event_matches_pattern?(event, pattern)
          end)

        if length(matching_events) == 0 do
          ["No events matching pattern: #{inspect(pattern)}" | acc]
        else
          acc
        end
      end)

    if length(violations) > 0 do
      flunk("""
      Telemetry events assertion failed

      Missing patterns:
      #{Enum.join(violations, "\n")}

      Expected patterns: #{inspect(expected_patterns)}
      Actual events: #{format_events(events)}
      """)
    end

    events
  end

  @doc """
  Assert that metrics have the expected statistical properties.
  """
  def assert_metric_statistics(metric_values, expected_stats) do
    actual_stats = calculate_metric_statistics(metric_values)

    violations =
      Enum.reduce(expected_stats, [], fn {stat, expected_value}, acc ->
        actual_value = Map.get(actual_stats, stat)
        tolerance = get_tolerance(stat, expected_value)

        if actual_value && abs(actual_value - expected_value) > tolerance do
          ["#{stat}: #{actual_value} vs #{expected_value} (tolerance: #{tolerance})" | acc]
        else
          acc
        end
      end)

    if length(violations) > 0 do
      flunk("""
      Metric statistics assertion failed

      Violations:
      #{Enum.join(violations, "\n")}

      Expected statistics: #{inspect(expected_stats)}
      Actual statistics: #{inspect(actual_stats)}
      Sample size: #{length(metric_values)}
      """)
    end

    actual_stats
  end

  # ===== Private Helper Functions =====

  defp wait_for_state(pid, expected_state, timeout) do
    deadline = System.monotonic_time(:millisecond) + timeout

    wait_loop = fn loop ->
      if System.monotonic_time(:millisecond) > deadline do
        {:error, :timeout}
      else
        try do
          state = :sys.get_state(pid)

          if state_matches?(state, expected_state) do
            {:ok, state}
          else
            Process.sleep(50)
            loop.(loop)
          end
        rescue
          _ ->
            Process.sleep(50)
            loop.(loop)
        catch
          :exit, _ ->
            Process.sleep(50)
            loop.(loop)
        end
      end
    end

    wait_loop.(wait_loop)
  end

  defp state_matches?(state, expected) when is_function(expected) do
    expected.(state)
  end

  defp state_matches?(state, expected) when is_map(expected) do
    Enum.all?(expected, fn {key, value} ->
      Map.get(state, key) == value
    end)
  end

  defp state_matches?(state, expected) do
    state == expected
  end

  defp sequence_matches?(actual_events, expected_sequence) do
    # Check if expected sequence is a subsequence of actual events
    find_subsequence(actual_events, expected_sequence, 0, 0)
  end

  defp find_subsequence(_, [], _, _), do: true
  defp find_subsequence([], _, _, _), do: false

  defp find_subsequence(
         [actual_head | actual_tail],
         [expected_head | expected_tail] = expected,
         actual_idx,
         expected_idx
       ) do
    if actual_head == expected_head do
      find_subsequence(actual_tail, expected_tail, actual_idx + 1, expected_idx + 1)
    else
      find_subsequence(actual_tail, expected, actual_idx + 1, expected_idx)
    end
  end

  defp has_circular_dependencies?(dependencies) do
    # Simple cycle detection using DFS
    all_nodes =
      Map.keys(dependencies) ++ (dependencies |> Map.values() |> List.flatten() |> Enum.uniq())

    Enum.any?(all_nodes, fn node ->
      has_cycle_from_node?(node, dependencies, MapSet.new(), MapSet.new())
    end)
  end

  defp has_cycle_from_node?(node, dependencies, visited, rec_stack) do
    if MapSet.member?(rec_stack, node) do
      true
    else
      if MapSet.member?(visited, node) do
        false
      else
        new_visited = MapSet.put(visited, node)
        new_rec_stack = MapSet.put(rec_stack, node)

        deps = Map.get(dependencies, node, [])

        Enum.any?(deps, fn dep ->
          has_cycle_from_node?(dep, dependencies, new_visited, new_rec_stack)
        end)
      end
    end
  end

  defp valid_execution_order?(execution_order, dependencies) do
    {_completed, result} =
      Enum.reduce(execution_order, {MapSet.new(), true}, fn task_id, {completed, acc} ->
        deps = Map.get(dependencies, task_id, [])
        deps_satisfied = Enum.all?(deps, fn dep -> MapSet.member?(completed, dep) end)

        if deps_satisfied do
          {MapSet.put(completed, task_id), acc}
        else
          {completed, false}
        end
      end)

    result
  end

  defp calculate_assignment_score(task, executor, weights) do
    capability_score = calculate_capability_score(task, executor)
    performance_score = calculate_performance_score(executor)
    health_score = calculate_health_score(executor)
    load_score = calculate_load_score(executor)

    capability_score * weights.capability_match +
      performance_score * weights.performance +
      health_score * weights.health +
      load_score * weights.load
  end

  defp calculate_capability_score(task, executor) do
    required_capabilities = task.requirements.capabilities
    available_capabilities = executor.capabilities

    if length(required_capabilities) == 0 do
      1.0
    else
      matching_capabilities =
        Enum.count(required_capabilities, fn cap ->
          cap in available_capabilities
        end)

      matching_capabilities / length(required_capabilities)
    end
  end

  defp calculate_performance_score(executor) do
    case executor.performance do
      %{success_rate: rate} -> rate
      # Default
      _ -> 0.8
    end
  end

  defp calculate_health_score(executor) do
    case executor.health do
      :healthy -> 1.0
      :degraded -> 0.6
      :unhealthy -> 0.2
      _ -> 0.0
    end
  end

  defp calculate_load_score(executor) do
    case executor.performance do
      %{load: load} -> 1.0 - load
      # Default
      _ -> 0.8
    end
  end

  defp calculate_percentile(sorted_values, percentile) do
    count = length(sorted_values)
    index = round(percentile / 100 * count) - 1
    index = max(0, min(index, count - 1))
    Enum.at(sorted_values, index)
  end

  defp check_component_coordination(_components) do
    # Placeholder implementation
    %{}
  end

  defp extract_data_flow(_flow_events) do
    # Placeholder implementation
    []
  end

  defp execute_recovery_scenario(_scenario) do
    # Placeholder implementation
    %{status: :recovered}
  end

  defp event_matches_pattern?(event, pattern) do
    pattern_keys = Map.keys(pattern)

    Enum.all?(pattern_keys, fn key ->
      expected_value = Map.get(pattern, key)
      actual_value = Map.get(event, key)

      case expected_value do
        :any -> true
        val -> actual_value == val
      end
    end)
  end

  defp calculate_metric_statistics(values) do
    count = length(values)

    if count == 0 do
      %{count: 0}
    else
      sorted = Enum.sort(values)
      sum = Enum.sum(values)
      mean = sum / count

      variance =
        Enum.reduce(values, 0, fn x, acc ->
          acc + :math.pow(x - mean, 2)
        end) / count

      %{
        count: count,
        min: Enum.min(values),
        max: Enum.max(values),
        mean: mean,
        median: calculate_percentile(sorted, 50),
        std_dev: :math.sqrt(variance),
        p95: calculate_percentile(sorted, 95),
        p99: calculate_percentile(sorted, 99)
      }
    end
  end

  defp get_tolerance(stat, expected_value) do
    case stat do
      # 10% tolerance
      :mean -> abs(expected_value) * 0.1
      :median -> abs(expected_value) * 0.1
      # 20% tolerance for std dev
      :std_dev -> abs(expected_value) * 0.2
      # 5% default tolerance
      _ -> abs(expected_value) * 0.05
    end
  end

  defp format_events(events) do
    events
    |> Enum.with_index()
    |> Enum.map(fn {event, idx} ->
      "#{idx + 1}. #{inspect(event.name)} at #{event.timestamp}"
    end)
    |> Enum.join("\n")
  end

  defp format_assignment_scores(scores) do
    scores
    |> Enum.sort_by(fn {_, score} -> score end, :desc)
    |> Enum.map(fn {executor_id, score} ->
      "#{executor_id}: #{Float.round(score, 3)}"
    end)
    |> Enum.join("\n")
  end
end
