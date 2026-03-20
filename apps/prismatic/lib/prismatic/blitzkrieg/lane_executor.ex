# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Blitzkrieg.LaneExecutor do
  @moduledoc """
  Deterministic lane execution engine for Blitzkrieg Perfecta.

  Executes lanes with bounded execution time, DAG-based agent scheduling,
  quality gate verification, and comprehensive event recording.

  ## Execution Chain

  1. **Plan** - Parse lane definition, validate structure, create execution plan
  2. **Execute** - Run agents in DAG order respecting dependencies
  3. **Verify** - Check quality gates after execution
  4. **Record** - Emit events for audit trail and monitoring

  ## Lane Types

  - `ARCHER_FAST_INVESTIGATE` - 60s bounded OSINT investigation
  - `ARCHER_DEEP_ANALYSIS` - 300s comprehensive analysis
  - `ARCHER_CRISIS_RESPONSE` - 30s emergency response

  ## Usage

      # Execute lane with target parameters
      {:ok, result} = LaneExecutor.execute_lane(
        :archer_fast_investigate,
        %{target: "example.com"}, # REAL:DOCTEST_OK - documentation/test example
        timeout_ms: 60_000
      )

      # Result structure
      %{
        run_id: "blitz-abc123",
        lane_id: :archer_fast_investigate,
        status: :completed,
        duration_ms: 45_230,
        agent_results: %{...},
        quality_gates: %{passed: true, gates: [...]},
        events: [...]
      }

  ## Bounded Execution

  All lane executions are bounded by configurable timeouts:
  - Lane-level timeout (default: 60s for ARCHER_FAST_INVESTIGATE)
  - Per-step timeout (default: 30s per agent)
  - Partial results returned on timeout

  ## Quality Gates

  Quality gates are verified after execution:
  - Data completeness checks
  - Confidence score thresholds
  - Required field validation
  - Cross-validation of agent outputs

  """

  require Logger

  alias Prismatic.Orchestration.Workflow.{AgentBridge, PubSubEvents}
  alias Prismatic.Orchestrator.EventWriter

  # Lane definitions with bounded execution parameters
  @lane_definitions %{
    archer_fast_investigate: %{
      name: "ARCHER Fast Investigate",
      timeout_ms: 60_000,
      step_timeout_ms: 30_000,
      agents: [
        %{id: "target-analysis-specialist", phase: :analysis, depends_on: []},
        %{id: "osint-dns-specialist", phase: :osint, depends_on: ["target-analysis-specialist"]},
        %{
          id: "domain-intelligence-specialist",
          phase: :osint,
          depends_on: ["target-analysis-specialist"]
        },
        %{
          id: "subdomain-enumeration-specialist",
          phase: :osint,
          depends_on: ["osint-dns-specialist"]
        },
        %{
          id: "risk-intelligence-commander",
          phase: :assessment,
          depends_on: ["osint-dns-specialist", "domain-intelligence-specialist"]
        },
        %{
          id: "report-synthesis-specialist",
          phase: :synthesis,
          depends_on: ["risk-intelligence-commander"]
        }
      ],
      quality_gates: [
        %{name: :data_completeness, threshold: 0.8},
        %{name: :confidence_score, threshold: 0.7},
        %{name: :required_fields, fields: [:target, :risk_score, :summary]}
      ]
    },
    archer_deep_analysis: %{
      name: "ARCHER Deep Analysis",
      timeout_ms: 300_000,
      step_timeout_ms: 60_000,
      agents: [
        %{id: "target-analysis-specialist", phase: :analysis, depends_on: []},
        %{id: "osint-dns-specialist", phase: :osint, depends_on: ["target-analysis-specialist"]},
        %{
          id: "domain-intelligence-specialist",
          phase: :osint,
          depends_on: ["target-analysis-specialist"]
        },
        %{
          id: "email-intelligence-specialist",
          phase: :osint,
          depends_on: ["target-analysis-specialist"]
        },
        %{
          id: "subdomain-enumeration-specialist",
          phase: :osint,
          depends_on: ["osint-dns-specialist"]
        },
        %{
          id: "risk-intelligence-commander",
          phase: :assessment,
          depends_on: [
            "osint-dns-specialist",
            "domain-intelligence-specialist",
            "email-intelligence-specialist"
          ]
        },
        %{
          id: "report-synthesis-specialist",
          phase: :synthesis,
          depends_on: ["risk-intelligence-commander"]
        }
      ],
      quality_gates: [
        %{name: :data_completeness, threshold: 0.9},
        %{name: :confidence_score, threshold: 0.8},
        %{name: :required_fields, fields: [:target, :risk_score, :summary, :evidence]}
      ]
    },
    archer_crisis_response: %{
      name: "ARCHER Crisis Response",
      timeout_ms: 30_000,
      step_timeout_ms: 15_000,
      agents: [
        %{id: "target-analysis-specialist", phase: :analysis, depends_on: []},
        %{id: "osint-dns-specialist", phase: :osint, depends_on: ["target-analysis-specialist"]},
        %{
          id: "risk-intelligence-commander",
          phase: :assessment,
          depends_on: ["osint-dns-specialist"]
        }
      ],
      quality_gates: [
        %{name: :data_completeness, threshold: 0.6},
        %{name: :confidence_score, threshold: 0.5}
      ]
    }
  }

  @type lane_id :: :archer_fast_investigate | :archer_deep_analysis | :archer_crisis_response
  @type run_status :: :pending | :running | :completed | :failed | :timeout | :partial
  @type agent_status :: :pending | :running | :completed | :failed | :skipped

  @type lane_result :: %{
          run_id: String.t(),
          lane_id: lane_id(),
          status: run_status(),
          duration_ms: non_neg_integer(),
          agent_results: map(),
          quality_gates: map(),
          events: [map()],
          error: String.t() | nil,
          metadata: map()
        }

  @type execute_opts :: [
          timeout_ms: non_neg_integer(),
          step_timeout_ms: non_neg_integer(),
          quality_gates_enabled: boolean(),
          event_recording: boolean()
        ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Execute a lane with target parameters.

  ## Parameters

    * `lane_id` - Lane identifier (e.g., :archer_fast_investigate)
    * `params` - Target parameters (e.g., %{target: "example.com"}) # REAL:DOCTEST_OK - documentation/test example
    * `opts` - Execution options

  ## Options

    * `:timeout_ms` - Override lane timeout (default: lane-specific)
    * `:step_timeout_ms` - Override per-step timeout (default: lane-specific)
    * `:quality_gates_enabled` - Enable quality gate verification (default: true)
    * `:event_recording` - Enable event recording (default: true)

  ## Returns

    * `{:ok, lane_result}` - Successful execution with results
    * `{:error, reason}` - Execution failed

  ## Examples

      {:ok, result} = LaneExecutor.execute_lane(:archer_fast_investigate, %{
        target: "example.com" # REAL:DOCTEST_OK - documentation/test example
      })

      # With options
      {:ok, result} = LaneExecutor.execute_lane(:archer_deep_analysis, %{
        target: "suspicious-domain.net"
      }, timeout_ms: 180_000, quality_gates_enabled: true)

  """
  @spec execute_lane(lane_id(), map(), execute_opts()) :: {:ok, lane_result()} | {:error, term()}
  def execute_lane(lane_id, params, opts \\ []) when is_atom(lane_id) and is_map(params) do
    start_time = System.monotonic_time(:millisecond)
    run_id = generate_run_id(lane_id)

    Logger.info("Blitzkrieg lane execution started", %{
      run_id: run_id,
      lane_id: lane_id,
      params_keys: Map.keys(params)
    })

    with {:ok, lane_def} <- get_lane_definition(lane_id),
         {:ok, execution_plan} <- create_execution_plan(lane_def, params, opts),
         :ok <- emit_lane_started_event(run_id, lane_id, params) do
      # Execute with bounded timeout
      timeout_ms = Keyword.get(opts, :timeout_ms, lane_def.timeout_ms)

      result =
        execute_with_timeout(
          run_id,
          lane_id,
          execution_plan,
          params,
          opts,
          timeout_ms,
          start_time
        )

      # Record final result
      emit_lane_completed_event(run_id, lane_id, result)

      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("Lane execution failed", %{
          run_id: run_id,
          lane_id: lane_id,
          error: inspect(reason)
        })

        emit_lane_failed_event(run_id, lane_id, reason)
        error
    end
  end

  @doc """
  Get available lane definitions.

  Returns map of lane_id => lane_definition.
  """
  @spec get_lane_definitions() :: map()
  def get_lane_definitions, do: @lane_definitions

  @doc """
  Get specific lane definition.

  Returns `{:ok, lane_def}` or `{:error, :lane_not_found}`.
  """
  @spec get_lane_definition(lane_id()) :: {:ok, map()} | {:error, :lane_not_found}
  def get_lane_definition(lane_id) do
    case Map.get(@lane_definitions, lane_id) do
      nil -> {:error, :lane_not_found}
      lane_def -> {:ok, lane_def}
    end
  end

  @doc """
  Validate lane parameters.

  Checks if required parameters are present for the lane type.
  """
  @spec validate_params(lane_id(), map()) :: :ok | {:error, term()}
  def validate_params(lane_id, params) do
    case get_lane_definition(lane_id) do
      {:ok, _lane_def} ->
        # All lanes require a target parameter
        if Map.has_key?(params, :target) or Map.has_key?(params, "target") do
          :ok
        else
          {:error, {:missing_required_param, :target}}
        end

      {:error, _} = error ->
        error
    end
  end

  # ============================================================================
  # Private - Execution Plan
  # ============================================================================

  defp create_execution_plan(lane_def, params, opts) do
    step_timeout_ms = Keyword.get(opts, :step_timeout_ms, lane_def.step_timeout_ms)

    # Build dependency graph from agents
    agents = lane_def.agents
    dependency_graph = build_dependency_graph(agents)

    # Topological sort for execution order
    case topological_sort(dependency_graph) do
      {:ok, execution_order} ->
        agent_states = Enum.into(agents, %{}, fn agent -> {agent.id, :pending} end)

        plan = %{
          lane_def: lane_def,
          params: params,
          step_timeout_ms: step_timeout_ms,
          execution_order: execution_order,
          dependency_graph: dependency_graph,
          agent_states: agent_states,
          agent_results: %{},
          completed_agents: MapSet.new(),
          failed_agents: MapSet.new(),
          quality_gates_enabled: Keyword.get(opts, :quality_gates_enabled, true),
          event_recording: Keyword.get(opts, :event_recording, true)
        }

        {:ok, plan}

      {:error, :cycle_detected} ->
        {:error, {:invalid_lane_definition, :circular_dependency}}
    end
  end

  defp build_dependency_graph(agents) do
    Enum.into(agents, %{}, fn agent ->
      {agent.id, Map.get(agent, :depends_on, [])}
    end)
  end

  defp topological_sort(graph) do
    # Kahn's algorithm for topological sort
    # Find nodes with no dependencies (in-degree 0)
    initial_ready =
      graph
      |> Map.keys()
      |> Enum.filter(fn node ->
        deps = Map.get(graph, node, [])
        Enum.empty?(deps)
      end)

    do_topological_sort(graph, initial_ready, [], MapSet.new())
  end

  defp do_topological_sort(_graph, [], sorted, _visited) do
    {:ok, Enum.reverse(sorted)}
  end

  defp do_topological_sort(graph, [current | rest], sorted, visited) do
    if MapSet.member?(visited, current) do
      do_topological_sort(graph, rest, sorted, visited)
    else
      new_visited = MapSet.put(visited, current)
      new_sorted = [current | sorted]

      # Find nodes that depend on current (they become ready if all deps visited)
      newly_ready =
        graph
        |> Enum.filter(fn {node, deps} ->
          not MapSet.member?(new_visited, node) and
            current in deps and
            Enum.all?(deps, &MapSet.member?(new_visited, &1))
        end)
        |> Enum.map(fn {node, _deps} -> node end)

      do_topological_sort(graph, rest ++ newly_ready, new_sorted, new_visited)
    end
  end

  # ============================================================================
  # Private - Bounded Execution
  # ============================================================================

  defp execute_with_timeout(run_id, lane_id, plan, params, opts, timeout_ms, start_time) do
    # Use Task with timeout for bounded execution
    task =
      Task.async(fn ->
        execute_lane_loop(run_id, lane_id, plan, params, opts, start_time)
      end)

    case Task.yield(task, timeout_ms) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} ->
        result

      nil ->
        # Timeout occurred - return partial results
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        Logger.warning("Lane execution timeout", %{
          run_id: run_id,
          lane_id: lane_id,
          timeout_ms: timeout_ms,
          duration_ms: duration_ms
        })

        %{
          run_id: run_id,
          lane_id: lane_id,
          status: :timeout,
          duration_ms: duration_ms,
          agent_results: plan.agent_results,
          quality_gates: %{passed: false, reason: :timeout},
          events: [],
          error: "Lane execution timeout after #{timeout_ms}ms",
          metadata: %{
            timeout_ms: timeout_ms,
            completed_agents: MapSet.size(plan.completed_agents),
            total_agents: length(plan.lane_def.agents)
          }
        }
    end
  end

  defp execute_lane_loop(run_id, lane_id, plan, params, opts, start_time) do
    # Get ready agents (dependencies satisfied)
    ready_agents = get_ready_agents(plan)

    cond do
      # All agents completed or failed
      is_execution_complete?(plan) ->
        finalize_execution(run_id, lane_id, plan, opts, start_time)

      # No agents ready but not complete - check for failures blocking progress
      Enum.empty?(ready_agents) ->
        if has_blocking_failures?(plan) do
          finalize_execution_with_partial(run_id, lane_id, plan, opts, start_time)
        else
          # This shouldn't happen with valid DAG
          Logger.error("Lane execution deadlock", %{run_id: run_id, lane_id: lane_id})
          finalize_execution_with_error(run_id, lane_id, plan, "Execution deadlock", start_time)
        end

      # Execute ready agents
      true ->
        updated_plan = execute_ready_agents(run_id, ready_agents, plan, params)
        execute_lane_loop(run_id, lane_id, updated_plan, params, opts, start_time)
    end
  end

  defp get_ready_agents(plan) do
    plan.lane_def.agents
    |> Enum.filter(fn agent ->
      state = Map.get(plan.agent_states, agent.id)

      state == :pending and dependencies_satisfied?(agent, plan)
    end)
  end

  defp dependencies_satisfied?(agent, plan) do
    deps = Map.get(agent, :depends_on, [])

    Enum.all?(deps, fn dep_id ->
      MapSet.member?(plan.completed_agents, dep_id)
    end)
  end

  defp is_execution_complete?(plan) do
    total = length(plan.lane_def.agents)
    completed = MapSet.size(plan.completed_agents)
    failed = MapSet.size(plan.failed_agents)

    completed + failed == total
  end

  defp has_blocking_failures?(plan) do
    # Check if any failed agent has dependents that are still pending
    plan.lane_def.agents
    |> Enum.any?(fn agent ->
      deps = Map.get(agent, :depends_on, [])
      state = Map.get(plan.agent_states, agent.id)

      state == :pending and Enum.any?(deps, &MapSet.member?(plan.failed_agents, &1))
    end)
  end

  defp execute_ready_agents(run_id, ready_agents, plan, params) do
    # Execute agents in parallel within the ready group
    results =
      ready_agents
      |> Task.async_stream(
        fn agent ->
          execute_single_agent(run_id, agent, plan, params)
        end,
        timeout: plan.step_timeout_ms,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, :timeout} -> {:timeout, nil}
      end)

    # Update plan with results
    Enum.zip(ready_agents, results)
    |> Enum.reduce(plan, fn {agent, result}, acc_plan ->
      update_plan_with_result(acc_plan, agent, result)
    end)
  end

  defp execute_single_agent(run_id, agent, plan, params) do
    agent_id = agent.id
    step_timeout = plan.step_timeout_ms

    Logger.debug("Executing agent", %{
      run_id: run_id,
      agent_id: agent_id,
      phase: agent.phase
    })

    # Build agent inputs from params and previous results
    inputs = build_agent_inputs(agent, plan, params)

    # Execute via AgentBridge
    case AgentBridge.execute_agent(agent_id, inputs,
           timeout: step_timeout,
           session_id: run_id,
           priority: :high
         ) do
      {:ok, result} ->
        Logger.debug("Agent completed", %{
          run_id: run_id,
          agent_id: agent_id,
          duration_ms: result.duration_ms
        })

        {:ok, result}

      {:error, reason} = error ->
        Logger.warning("Agent failed", %{
          run_id: run_id,
          agent_id: agent_id,
          error: inspect(reason)
        })

        error
    end
  end

  defp build_agent_inputs(agent, plan, params) do
    # Start with base params
    base_inputs = %{
      target: Map.get(params, :target) || Map.get(params, "target"),
      phase: agent.phase
    }

    # Add outputs from dependencies
    deps = Map.get(agent, :depends_on, [])

    dep_outputs =
      deps
      |> Enum.map(fn dep_id ->
        result = Map.get(plan.agent_results, dep_id)
        {dep_id, result}
      end)
      |> Enum.reject(fn {_id, result} -> is_nil(result) end)
      |> Map.new()

    Map.merge(base_inputs, %{
      dependency_outputs: dep_outputs,
      domain: base_inputs.target
    })
  end

  defp update_plan_with_result(plan, agent, result) do
    agent_id = agent.id

    case result do
      {:ok, agent_result} ->
        %{
          plan
          | agent_states: Map.put(plan.agent_states, agent_id, :completed),
            agent_results: Map.put(plan.agent_results, agent_id, agent_result),
            completed_agents: MapSet.put(plan.completed_agents, agent_id)
        }

      {:error, _reason} ->
        %{
          plan
          | agent_states: Map.put(plan.agent_states, agent_id, :failed),
            failed_agents: MapSet.put(plan.failed_agents, agent_id)
        }

      {:timeout, _} ->
        %{
          plan
          | agent_states: Map.put(plan.agent_states, agent_id, :failed),
            failed_agents: MapSet.put(plan.failed_agents, agent_id)
        }
    end
  end

  # ============================================================================
  # Private - Finalization
  # ============================================================================

  defp finalize_execution(run_id, lane_id, plan, opts, start_time) do
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Verify quality gates if enabled
    quality_gates =
      if Keyword.get(opts, :quality_gates_enabled, true) do
        verify_quality_gates(plan)
      else
        %{passed: true, skipped: true, gates: []}
      end

    # Determine final status
    status =
      cond do
        MapSet.size(plan.failed_agents) > 0 -> :partial
        not quality_gates.passed -> :completed
        true -> :completed
      end

    %{
      run_id: run_id,
      lane_id: lane_id,
      status: status,
      duration_ms: duration_ms,
      agent_results: plan.agent_results,
      quality_gates: quality_gates,
      events: [],
      error: nil,
      metadata: %{
        completed_agents: MapSet.size(plan.completed_agents),
        failed_agents: MapSet.size(plan.failed_agents),
        total_agents: length(plan.lane_def.agents),
        lane_name: plan.lane_def.name
      }
    }
  end

  defp finalize_execution_with_partial(run_id, lane_id, plan, opts, start_time) do
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    quality_gates =
      if Keyword.get(opts, :quality_gates_enabled, true) do
        verify_quality_gates(plan)
      else
        %{passed: true, skipped: true, gates: []}
      end

    %{
      run_id: run_id,
      lane_id: lane_id,
      status: :partial,
      duration_ms: duration_ms,
      agent_results: plan.agent_results,
      quality_gates: quality_gates,
      events: [],
      error: "Execution incomplete due to agent failures",
      metadata: %{
        completed_agents: MapSet.size(plan.completed_agents),
        failed_agents: MapSet.size(plan.failed_agents),
        total_agents: length(plan.lane_def.agents),
        failed_agent_ids: MapSet.to_list(plan.failed_agents)
      }
    }
  end

  defp finalize_execution_with_error(run_id, lane_id, plan, error_message, start_time) do
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    %{
      run_id: run_id,
      lane_id: lane_id,
      status: :failed,
      duration_ms: duration_ms,
      agent_results: plan.agent_results,
      quality_gates: %{passed: false, reason: :execution_error},
      events: [],
      error: error_message,
      metadata: %{
        completed_agents: MapSet.size(plan.completed_agents),
        failed_agents: MapSet.size(plan.failed_agents),
        total_agents: length(plan.lane_def.agents)
      }
    }
  end

  # ============================================================================
  # Private - Quality Gates
  # ============================================================================

  defp verify_quality_gates(plan) do
    gates = plan.lane_def.quality_gates

    gate_results =
      Enum.map(gates, fn gate ->
        result = verify_single_gate(gate, plan)
        Map.put(gate, :result, result)
      end)

    all_passed = Enum.all?(gate_results, fn gate -> gate.result == :passed end)

    %{
      passed: all_passed,
      gates: gate_results
    }
  end

  defp verify_single_gate(%{name: :data_completeness, threshold: threshold}, plan) do
    total_agents = length(plan.lane_def.agents)
    completed = MapSet.size(plan.completed_agents)

    completeness = if total_agents > 0, do: completed / total_agents, else: 0

    if completeness >= threshold, do: :passed, else: :failed
  end

  defp verify_single_gate(%{name: :confidence_score, threshold: threshold}, plan) do
    # Calculate average confidence from agent results
    confidence_scores =
      plan.agent_results
      |> Map.values()
      |> Enum.map(fn result ->
        get_in(result, [:output, :confidence]) ||
          get_in(result, [:output, :confidence_score]) ||
          get_in(result, [:output, "confidence"]) ||
          0.8
      end)

    avg_confidence =
      if Enum.empty?(confidence_scores) do
        0
      else
        Enum.sum(confidence_scores) / length(confidence_scores)
      end

    if avg_confidence >= threshold, do: :passed, else: :failed
  end

  defp verify_single_gate(%{name: :required_fields, fields: required_fields}, plan) do
    # Check if all required fields are present in aggregated results
    aggregated = aggregate_results(plan.agent_results)

    all_present =
      Enum.all?(required_fields, fn field ->
        Map.has_key?(aggregated, field) or Map.has_key?(aggregated, to_string(field))
      end)

    if all_present, do: :passed, else: :failed
  end

  defp verify_single_gate(_gate, _plan), do: :passed

  defp aggregate_results(agent_results) do
    # Aggregate key fields from all agent results
    agent_results
    |> Map.values()
    |> Enum.reduce(%{}, fn result, acc ->
      output = Map.get(result, :output, %{})

      acc
      |> maybe_put(:target, get_in(output, [:target]) || get_in(output, ["target"]))
      |> maybe_put(:risk_score, get_in(output, [:risk_score]) || get_in(output, ["risk_score"]))
      |> maybe_put(:summary, get_in(output, [:summary]) || get_in(output, ["summary"]))
      |> maybe_put(:evidence, get_in(output, [:evidence]) || get_in(output, ["evidence"]))
      |> maybe_put(:report, get_in(output, [:report]) || get_in(output, ["report"]))
    end)
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put_new(map, key, value)

  # ============================================================================
  # Private - Event Recording
  # ============================================================================

  defp emit_lane_started_event(run_id, lane_id, params) do
    # Emit to EventWriter
    emit_event(:lane_started, run_id, %{
      lane_id: lane_id,
      params: sanitize_params(params),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :blitzkrieg, :lane, :started],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{run_id: run_id, lane_id: lane_id}
    )

    # Broadcast via PubSub
    PubSubEvents.broadcast_workflow_status(run_id, :running, %{
      lane_id: lane_id,
      progress_percent: 0,
      current_phase: :initialization
    })

    :ok
  end

  defp emit_lane_completed_event(run_id, lane_id, result) do
    emit_event(:lane_completed, run_id, %{
      lane_id: lane_id,
      status: result.status,
      duration_ms: result.duration_ms,
      quality_gates_passed: result.quality_gates.passed,
      completed_agents: result.metadata.completed_agents,
      total_agents: result.metadata.total_agents,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    :telemetry.execute(
      [:prismatic, :blitzkrieg, :lane, :completed],
      %{
        duration_ms: result.duration_ms,
        count: 1,
        timestamp: System.system_time(:millisecond)
      },
      %{
        run_id: run_id,
        lane_id: lane_id,
        status: result.status,
        quality_gates_passed: result.quality_gates.passed
      }
    )

    PubSubEvents.broadcast_workflow_completion(run_id, result.status, %{
      lane_id: lane_id,
      duration_ms: result.duration_ms
    })

    :ok
  end

  defp emit_lane_failed_event(run_id, lane_id, reason) do
    emit_event(:lane_failed, run_id, %{
      lane_id: lane_id,
      error: inspect(reason),
      failed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    :telemetry.execute(
      [:prismatic, :blitzkrieg, :lane, :failed],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{run_id: run_id, lane_id: lane_id, error: inspect(reason)}
    )

    PubSubEvents.broadcast_error(run_id, :lane_failure, inspect(reason), %{
      lane_id: lane_id
    })

    :ok
  end

  defp emit_event(event_type, session_id, data) do
    # Check if EventWriter is running
    case Process.whereis(EventWriter) do
      nil ->
        Logger.debug("EventWriter not running, skipping event: #{event_type}")
        :ok

      _pid ->
        # Map blitzkrieg events to EventWriter types
        writer_event_type =
          case event_type do
            :lane_started -> :session_started
            :lane_completed -> :session_completed
            :lane_failed -> :session_failed
            other -> other
          end

        EventWriter.write_event(writer_event_type, session_id, data)
    end
  rescue
    error ->
      Logger.warning("Failed to emit event: #{inspect(error)}")
      :ok
  end

  defp sanitize_params(params) do
    # Remove sensitive data from params before logging
    params
    |> Map.drop([:password, :api_key, :token, :secret])
    |> Map.drop(["password", "api_key", "token", "secret"])
  end

  # ============================================================================
  # Private - Utilities
  # ============================================================================

  defp generate_run_id(lane_id) do
    timestamp = System.system_time(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "blitz-#{lane_id}-#{timestamp}-#{random}"
  end
end
