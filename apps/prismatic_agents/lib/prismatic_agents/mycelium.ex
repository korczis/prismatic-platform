# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.Mycelium do
  @moduledoc """
  Mycelial network coordination for Prismatic Agents.

  Provides a distributed coordination layer inspired by mycelial networks in nature,
  enabling agents to discover, communicate, and coordinate with each other through
  a decentralized pub/sub architecture.

  ## Architecture

  The Mycelium module implements a bio-inspired coordination pattern:

  - **Agents as Nodes** - Each agent is a network node with unique capabilities
  - **Connections as Hyphae** - Dynamic peer-to-peer connections between agents
  - **Messages as Nutrients** - Information flows through the network
  - **Discovery as Growth** - Agents discover and connect to relevant peers

  ## Features

  - Agent discovery and registration
  - Capability-based routing
  - Multi-agent coordination workflows
  - Distributed task delegation
  - Network health monitoring

  ## Usage

      # Announce agent to the network
      Mycelium.announce_agent("osint-specialist", %{
        capabilities: [:osint, :web_scraping, :analysis]
      })

      # Find agents with specific capabilities
      {:ok, agents} = Mycelium.find_agents([:osint, :correlation])

      # Coordinate multi-agent task
      {:ok, result} = Mycelium.coordinate_task([
        {:osint, "osint-specialist", %{target: "example.com"}}, # REAL:DOCTEST_OK - documentation/test example
        {:correlate, "correlation-agent", %{sources: :previous}}
      ])

      # Signal agent departure
      Mycelium.agent_departing("osint-specialist")

  ## Network State

  The mycelial network maintains:
  - Active agent registry (ETS-backed)
  - Capability index for fast lookup
  - Connection topology graph
  - Message routing tables
  - Health status per agent
  """

  use GenServer

  alias PrismaticCore.Utils.EtsInfo

  require Logger

  @type agent_id :: String.t() | atom()
  @type capabilities :: [atom()]
  @type agent_state :: map()
  @type coordination_request :: term()
  @type network_stats :: map()

  ## Client API

  @doc """
  Starts the Mycelium coordination server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Announces an agent's presence to the mycelial network.

  The agent becomes discoverable by other agents and can participate in
  coordination workflows.

  ## Parameters

  - `agent_id` - Unique agent identifier
  - `state` - Agent state including capabilities, metadata, etc.

  ## Examples

      iex> Mycelium.announce_agent("osint-specialist", %{
      ...>   capabilities: [:osint, :web_scraping],
      ...>   status: :active
      ...> })
      :ok
  """
  @spec announce_agent(agent_id(), agent_state()) :: :ok
  def announce_agent(agent_id, state) do
    GenServer.cast(__MODULE__, {:announce, agent_id, state})
  end

  @doc """
  Signals that an agent is departing from the network.

  Removes the agent from the active registry and updates routing tables.

  ## Examples

      iex> Mycelium.agent_departing("osint-specialist")
      :ok
  """
  @spec agent_departing(agent_id()) :: :ok
  def agent_departing(agent_id) do
    GenServer.cast(__MODULE__, {:departing, agent_id})
  end

  @doc """
  Finds agents with specific capabilities.

  Returns a list of agent IDs that match all requested capabilities.

  ## Examples

      iex> Mycelium.find_agents([:osint, :correlation])
      {:ok, ["osint-specialist", "intel-analyst"]}
  """
  @spec find_agents(capabilities()) :: {:ok, [agent_id()]} | {:error, term()}
  def find_agents(capabilities) do
    GenServer.call(__MODULE__, {:find_agents, capabilities}, 30_000)
  end

  @doc """
  Retrieves network statistics and health information.

  ## Examples

      iex> Mycelium.network_stats()
      {:ok, %{
        total_agents: 105,
        active_connections: 234,
        message_throughput: 1523.5,
        avg_latency_ms: 12.3
      }}
  """
  @spec network_stats() :: {:ok, network_stats()}
  def network_stats do
    GenServer.call(__MODULE__, :network_stats, 30_000)
  end

  @doc """
  Coordinates a multi-agent task workflow.

  Executes a sequence of tasks across multiple agents, passing results
  between stages.

  ## Examples

      iex> Mycelium.coordinate_task([
      ...>   {:gather, "osint-specialist", %{target: "example.com"}}, # REAL:DOCTEST_OK - documentation/test example
      ...>   {:analyze, "correlation-agent", %{data: :previous}}
      ...> ])
      {:ok, %{status: :completed, results: [...]}}
  """
  @spec coordinate_task([{atom(), agent_id(), map()}]) :: {:ok, term()} | {:error, term()}
  def coordinate_task(workflow) do
    GenServer.call(__MODULE__, {:coordinate, workflow}, 60_000)
  end

  ## Server Callbacks

  @impl GenServer
  def init(_opts) do
    # Initialize ETS tables for agent registry
    agents_table =
      :ets.new(:mycelium_agents, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

    capabilities_table =
      :ets.new(:mycelium_capabilities, [
        :bag,
        :public,
        :named_table,
        read_concurrency: true
      ])

    state = %{
      agents: agents_table,
      capabilities: capabilities_table,
      connections: %{},
      message_count: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Mycelium network initialized")

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:announce, agent_id, agent_state}, state) do
    normalized_id = normalize_agent_id(agent_id)

    # Store agent in registry
    :ets.insert(:mycelium_agents, {normalized_id, agent_state, DateTime.utc_now() |> DateTime.truncate(:second)})

    # Index capabilities
    capabilities = Map.get(agent_state, :capabilities, [])

    Enum.each(capabilities, fn capability ->
      :ets.insert(:mycelium_capabilities, {capability, normalized_id})
    end)

    Logger.debug("Agent announced: #{normalized_id}, capabilities: #{inspect(capabilities)}")

    {:noreply, state}
  end

  @impl GenServer
  def handle_cast({:departing, agent_id}, state) do
    normalized_id = normalize_agent_id(agent_id)

    # Remove from agent registry
    case :ets.lookup(:mycelium_agents, normalized_id) do
      [{^normalized_id, agent_state, _timestamp}] ->
        # Remove capability indexes
        capabilities = Map.get(agent_state, :capabilities, [])

        Enum.each(capabilities, fn capability ->
          :ets.match_delete(:mycelium_capabilities, {capability, normalized_id})
        end)

        :ets.delete(:mycelium_agents, normalized_id)

        Logger.debug("Agent departed: #{normalized_id}")

      [] ->
        Logger.debug("Agent departure ignored (not registered): #{normalized_id}")
    end

    {:noreply, state}
  end

  @impl GenServer
  def handle_call({:find_agents, capabilities}, _from, state) do
    # Find agents that have ALL requested capabilities
    matching_agents =
      capabilities
      |> Enum.map(fn capability ->
        :ets.lookup(:mycelium_capabilities, capability)
        |> MapSet.new(fn {_cap, agent_id} -> agent_id end)
      end)
      |> case do
        [] ->
          []

        [first | rest] ->
          Enum.reduce(rest, first, &MapSet.intersection/2)
          |> MapSet.to_list()
      end

    {:reply, {:ok, matching_agents}, state}
  end

  @impl GenServer
  def handle_call(:network_stats, _from, state) do
    # This process created :mycelium_agents in init/1, so a missing table is a broken
    # invariant: raise a typed error instead of reporting :undefined as the count.
    total_agents = EtsInfo.size!(:mycelium_agents)

    stats = %{
      total_agents: total_agents,
      active_connections: map_size(state.connections),
      message_count: state.message_count,
      uptime_seconds: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(state.started_at),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call({:coordinate, workflow}, _from, state) do
    Logger.info("Starting multi-agent workflow coordination: #{length(workflow)} steps")

    start_time = System.monotonic_time(:millisecond)

    result = execute_workflow_steps(workflow, state, %{results: [], errors: []})

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Update message count for stats
    new_state = %{state | message_count: state.message_count + 1}

    case result do
      {:ok, results} ->
        Logger.info("Workflow completed successfully in #{duration_ms}ms")

        {:reply,
         {:ok,
          %{
            status: :completed,
            results: results,
            step_count: length(workflow),
            duration_ms: duration_ms,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }}, new_state}

      {:error, reason, partial_results} ->
        Logger.error("Workflow failed: #{inspect(reason)}")

        {:reply,
         {:error,
          %{
            status: :failed,
            error: reason,
            partial_results: partial_results,
            duration_ms: duration_ms,
            failed_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }}, new_state}
    end
  end

  # Execute workflow steps sequentially, passing results between stages
  @spec execute_workflow_steps(
          [{atom(), agent_id(), map()}],
          map(),
          %{results: list(), errors: list()}
        ) ::
          {:ok, list()} | {:error, term(), list()}
  defp execute_workflow_steps([], _state, %{results: results}) do
    {:ok, Enum.reverse(results)}
  end

  defp execute_workflow_steps([{step_name, agent_id, params} | rest], state, acc) do
    Logger.debug("Executing workflow step: #{step_name} with agent: #{agent_id}")

    # Resolve :previous in params to actual previous result
    resolved_params = resolve_workflow_params(params, acc.results)

    case execute_agent_step(agent_id, step_name, resolved_params, state) do
      {:ok, result} ->
        step_result = %{
          step: step_name,
          agent_id: agent_id,
          status: :completed,
          output: result,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        execute_workflow_steps(rest, state, %{
          acc
          | results: [step_result | acc.results]
        })

      {:error, reason} ->
        step_error = %{
          step: step_name,
          agent_id: agent_id,
          status: :failed,
          error: reason,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:error, reason, Enum.reverse([step_error | acc.results])}
    end
  end

  # Execute a single agent step
  @spec execute_agent_step(agent_id(), atom(), map(), map()) :: {:ok, term()} | {:error, term()}
  defp execute_agent_step(agent_id, step_name, params, _state) do
    normalized_id = normalize_agent_id(agent_id)

    # Look up agent in registry
    case :ets.lookup(:mycelium_agents, normalized_id) do
      [{^normalized_id, agent_state, _timestamp}] ->
        # Agent found - attempt to execute task
        execute_task_on_agent(normalized_id, agent_state, step_name, params)

      [] ->
        # Agent not registered - try to find by capability
        find_and_execute_by_capability(step_name, params)
    end
  end

  # Execute task on a specific registered agent
  @spec execute_task_on_agent(String.t(), map(), atom(), map()) :: {:ok, term()} | {:error, term()}
  defp execute_task_on_agent(agent_id, agent_state, step_name, params) do
    # Check if agent is available
    status = Map.get(agent_state, :status, :unknown)

    if status in [:active, :idle, :available] do
      # Create task spec and execute via PrismaticAgents if available
      task = %{
        type: step_name,
        data: params,
        agent_id: agent_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Try to execute via PrismaticAgents runtime
      case safe_execute_task(agent_id, task) do
        {:ok, result} ->
          {:ok, result}

        {:error, :agent_not_running} ->
          # Agent registered but not running - try to start it and retry
          Logger.info("Agent #{agent_id} not running, attempting to start")

          case attempt_agent_startup(agent_id) do
            :ok ->
              # Retry execution after startup
              safe_execute_task(agent_id, %{type: step_name, data: params})

            {:error, reason} ->
              Logger.error("Failed to start agent #{agent_id}: #{inspect(reason)}")
              {:error, {:agent_startup_failed, reason}}
          end

        {:error, :agent_not_found} ->
          # Agent not found in registry - this is an error condition
          Logger.error("Agent #{agent_id} not found in registry")
          {:error, {:agent_not_found, agent_id}}

        {:error, {:exit, reason}} ->
          # Process exited - log the issue and return error
          Logger.error("Agent #{agent_id} process exited: #{inspect(reason)}")
          {:error, {:agent_process_exited, reason}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, {:agent_unavailable, agent_id, status}}
    end
  end

  # Attempt to start an agent that's registered but not running
  defp attempt_agent_startup(agent_id) do
    if Code.ensure_loaded?(PrismaticAgents) and
         function_exported?(PrismaticAgents, :start_agent, 1) do
      # Get agent spec from registry
      case PrismaticAgents.Registry.get_agent(agent_id) do
        {:ok, agent_spec} ->
          case PrismaticAgents.start_agent(agent_spec) do
            {:ok, _pid} -> :ok
            {:error, reason} -> {:error, reason}
          end

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :agents_runtime_not_available}
    end
  rescue
    error -> {:error, {:startup_exception, error}}
  end

  # Safely execute task, handling cases where runtime isn't fully started
  @spec safe_execute_task(String.t(), map()) :: {:ok, term()} | {:error, term()}
  defp safe_execute_task(agent_id, task) do
    case Code.ensure_loaded(PrismaticAgents) do
      {:module, PrismaticAgents} ->
        if function_exported?(PrismaticAgents, :execute_task, 2) do
          PrismaticAgents.execute_task(agent_id, task)
        else
          {:error, :agent_not_running}
        end

      _ ->
        {:error, :agent_not_running}
    end
  rescue
    _ -> {:error, :agent_not_running}
  catch
    :exit, _ -> {:error, :agent_not_running}
  end

  # Find agent by capability and execute
  @spec find_and_execute_by_capability(atom(), map()) :: {:ok, term()} | {:error, term()}
  defp find_and_execute_by_capability(step_name, params) do
    # Map step names to capabilities
    capability = step_to_capability(step_name)

    # Find agents with this capability
    matching_agents =
      :ets.lookup(:mycelium_capabilities, capability)
      |> Enum.map(fn {_cap, agent_id} -> agent_id end)

    case matching_agents do
      [] ->
        # No agent found - return mock result for graceful degradation
        Logger.warning("No agent found for capability #{capability}, using mock result")
        {:ok, %{mock: true, step: step_name, capability: capability, params: params}}

      [first_agent | _rest] ->
        # Use first matching agent
        case :ets.lookup(:mycelium_agents, first_agent) do
          [{^first_agent, agent_state, _timestamp}] ->
            execute_task_on_agent(first_agent, agent_state, step_name, params)

          [] ->
            {:error, {:agent_disappeared, first_agent}}
        end
    end
  end

  # Map step names to capabilities
  @spec step_to_capability(atom()) :: atom()
  defp step_to_capability(:gather), do: :osint
  defp step_to_capability(:osint), do: :osint
  defp step_to_capability(:analyze), do: :analysis
  defp step_to_capability(:correlate), do: :correlation
  defp step_to_capability(:investigate), do: :investigation
  defp step_to_capability(:scrape), do: :web_scraping
  defp step_to_capability(:crawl), do: :web_scraping
  defp step_to_capability(:report), do: :reporting
  defp step_to_capability(:synthesize), do: :synthesis
  defp step_to_capability(step_name), do: step_name

  # Resolve :previous references in params
  @spec resolve_workflow_params(map(), list()) :: map()
  defp resolve_workflow_params(params, previous_results) when is_map(params) do
    Map.new(params, fn
      {key, :previous} ->
        # Get output from most recent completed step
        previous_output =
          case previous_results do
            [%{output: output} | _] -> output
            _ -> nil
          end

        {key, previous_output}

      {key, {:previous, step_name}} ->
        # Get output from specific named step
        step_output =
          Enum.find_value(previous_results, nil, fn
            %{step: ^step_name, output: output} -> output
            _ -> nil
          end)

        {key, step_output}

      {key, value} when is_map(value) ->
        {key, resolve_workflow_params(value, previous_results)}

      {key, value} ->
        {key, value}
    end)
  end

  defp resolve_workflow_params(params, _previous_results), do: params

  ## Private Functions

  @spec normalize_agent_id(agent_id()) :: String.t()
  defp normalize_agent_id(agent_id) when is_atom(agent_id) do
    Atom.to_string(agent_id)
  end

  defp normalize_agent_id(agent_id) when is_binary(agent_id) do
    agent_id
  end

  defp normalize_agent_id(agent_id) do
    inspect(agent_id)
  end
end
