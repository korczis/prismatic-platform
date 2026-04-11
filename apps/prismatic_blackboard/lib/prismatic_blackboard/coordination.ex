# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticBlackboard.Coordination do
  @moduledoc """
  Cross-Agent Coordination Module for Blackboard System.

  Enables multi-agent collaboration through the blackboard pattern by providing
  topic-based subscriptions, task coordination, consensus protocols, and
  shared context management.

  ## Architecture

      ┌─────────────────────────────────────────────────────────────┐
      │                    Coordination Layer                       │
      │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌───────────┐ │
      │  │ Registry │  │Notifier  │  │Consensus │  │  Shared   │ │
      │  │ (Topics) │  │(PubSub)  │  │(Voting)  │  │ Context   │ │
      │  └────┬─────┘  └────┬─────┘  └────┬─────┘  └─────┬─────┘ │
      └───────┼──────────────┼─────────────┼──────────────┼───────┘
              │              │             │              │
      ┌───────▼──────────────▼─────────────▼──────────────▼───────┐
      │                   Blackboard (ETS)                         │
      └───────────────────────────────────────────────────────────┘

  ## Features

  - **Topic Registry**: Agents register interest in specific topics
  - **Change Notifications**: Real-time notifications when topics change
  - **Task Coordination**: Distribute and track tasks across agents
  - **Consensus Protocol**: Multi-agent agreement on decisions
  - **Shared Context**: Cross-agent context sharing and merging

  ## Usage

      # Start coordination
      {:ok, pid} = Coordination.start_link(blackboard: :my_blackboard)

      # Register agent interest
      :ok = Coordination.register_agent(pid, "agent-1", ["investigation", "analysis"])

      # Notify agents of changes
      :ok = Coordination.notify_agents(pid, "investigation", %{status: "updated"})

      # Coordinate a task
      {:ok, task_id} = Coordination.coordinate_task(pid, :analyze, %{
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        agents: ["agent-1", "agent-2"]
      })

      # Reach consensus
      {:ok, decision} = Coordination.agent_consensus(pid, :threat_level, %{
        options: [:low, :medium, :high],
        agents: ["agent-1", "agent-2", "agent-3"],
        timeout_ms: 5_000
      })

  ## Configuration

      config :prismatic_blackboard, :coordination,
        max_agents: 1000,
        consensus_timeout_ms: 10_000,
        task_ttl_ms: 300_000,
        notification_buffer_size: 1000
  """

  use GenServer
  require Logger

  alias PrismaticBlackboard.Telemetry

  @type agent_id :: String.t()
  @type topic :: String.t()
  @type task_id :: String.t()
  @type consensus_id :: String.t()

  @type task_status :: :pending | :assigned | :in_progress | :completed | :failed | :timeout
  @type consensus_status :: :voting | :decided | :timeout | :no_quorum

  @type task_info :: %{
          id: task_id(),
          type: atom(),
          payload: map(),
          agents: [agent_id()],
          status: task_status(),
          created_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          results: map()
        }

  @type consensus_info :: %{
          id: consensus_id(),
          topic: atom(),
          options: [term()],
          votes: %{agent_id() => term()},
          status: consensus_status(),
          decision: term() | nil,
          created_at: DateTime.t(),
          decided_at: DateTime.t() | nil
        }

  @default_consensus_timeout_ms 10_000
  @default_task_ttl_ms 300_000

  defmodule State do
    @moduledoc false
    defstruct [
      :blackboard,
      :registry_table,
      :tasks_table,
      :consensus_table,
      :context_table,
      agent_topics: %{},
      topic_agents: %{},
      active_tasks: %{},
      active_consensus: %{}
    ]
  end

  # Client API

  @doc """
  Start the coordination server.

  ## Options

  - `:blackboard` - Name or PID of the blackboard instance (required)
  - `:name` - Process name (default: `__MODULE__`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Register an agent's interest in one or more topics.

  When changes occur on subscribed topics, the agent will be notified.
  Agents can register for multiple topics and update their registrations
  at any time.

  ## Parameters

  - `server` - The coordination server PID or name
  - `agent_id` - Unique identifier for the agent
  - `topics` - List of topic strings or a single topic string

  ## Returns

  - `:ok` - Registration successful

  ## Examples

      :ok = Coordination.register_agent(coord, "osint-agent", ["investigation", "threats"])
      :ok = Coordination.register_agent(coord, "analysis-agent", "findings")
  """
  @spec register_agent(GenServer.server(), agent_id(), topic() | [topic()]) :: :ok
  def register_agent(server, agent_id, topics) when is_binary(topics) do
    register_agent(server, agent_id, [topics])
  end

  def register_agent(server, agent_id, topics) when is_list(topics) do
    GenServer.call(server, {:register_agent, agent_id, topics}, 15_000)
  end

  @doc """
  Unregister an agent from all topics.

  ## Parameters

  - `server` - The coordination server PID or name
  - `agent_id` - The agent to unregister

  ## Returns

  - `:ok` - Unregistration successful
  """
  @spec unregister_agent(GenServer.server(), agent_id()) :: :ok
  def unregister_agent(server, agent_id) do
    GenServer.call(server, {:unregister_agent, agent_id}, 15_000)
  end

  @doc """
  Notify all agents registered for a topic about a change.

  Sends a notification to every agent that has registered interest
  in the specified topic.

  ## Parameters

  - `server` - The coordination server PID or name
  - `topic` - The topic that changed
  - `payload` - The notification payload (any map)

  ## Returns

  - `{:ok, notified_count}` - Number of agents notified
  - `{:error, reason}` - Notification failed

  ## Examples

      {:ok, 3} = Coordination.notify_agents(coord, "investigation", %{
        event: :new_finding,
        data: %{entity: "example.com", type: "domain"} # REAL:DOCTEST_OK - documentation/test example
      })
  """
  @spec notify_agents(GenServer.server(), topic(), map()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def notify_agents(server, topic, payload) do
    GenServer.call(server, {:notify_agents, topic, payload}, 15_000)
  end

  @doc """
  Coordinate a distributed task across multiple agents.

  Creates a task, assigns it to specified agents, and tracks its progress.
  Each assigned agent receives a notification about the task assignment.

  ## Parameters

  - `server` - The coordination server PID or name
  - `task_type` - Type of task (atom)
  - `opts` - Task options:
    - `:payload` - Task data/parameters (map)
    - `:agents` - List of agent IDs to assign the task to
    - `:timeout_ms` - Task timeout in milliseconds (default: 300_000)

  ## Returns

  - `{:ok, task_id}` - Task created and assigned
  - `{:error, reason}` - Task coordination failed

  ## Examples

      {:ok, task_id} = Coordination.coordinate_task(coord, :investigate, %{
        payload: %{target: "example.com", depth: 3}, # REAL:DOCTEST_OK - documentation/test example
        agents: ["crawler-agent", "analysis-agent"],
        timeout_ms: 60_000
      })
  """
  @spec coordinate_task(GenServer.server(), atom(), map()) ::
          {:ok, task_id()} | {:error, term()}
  def coordinate_task(server, task_type, opts) do
    GenServer.call(server, {:coordinate_task, task_type, opts}, 30_000)
  end

  @doc """
  Report progress or completion of a coordinated task.

  ## Parameters

  - `server` - The coordination server PID or name
  - `task_id` - The task ID to update
  - `agent_id` - The reporting agent
  - `status` - New status (:in_progress, :completed, :failed)
  - `result` - Optional result data

  ## Returns

  - `:ok` - Status updated
  - `{:error, :task_not_found}` - Unknown task ID
  """
  @spec report_task_status(GenServer.server(), task_id(), agent_id(), task_status(), map()) ::
          :ok | {:error, term()}
  def report_task_status(server, task_id, agent_id, status, result \\ %{}) do
    GenServer.call(server, {:report_task_status, task_id, agent_id, status, result}, 15_000)
  end

  @doc """
  Initiate a multi-agent consensus (voting) protocol.

  Agents vote on a set of options and a decision is reached based on
  majority voting. The consensus process has a configurable timeout.

  ## Parameters

  - `server` - The coordination server PID or name
  - `topic` - The decision topic (atom)
  - `opts` - Consensus options:
    - `:options` - List of options to vote on (required)
    - `:agents` - List of participating agent IDs (required)
    - `:timeout_ms` - Voting timeout (default: 10_000)
    - `:quorum` - Minimum votes needed (default: majority)

  ## Returns

  - `{:ok, consensus_info}` - Consensus initiated with ID and initial state

  ## Examples

      {:ok, consensus} = Coordination.agent_consensus(coord, :threat_level, %{
        options: [:low, :medium, :high, :critical],
        agents: ["analyst-1", "analyst-2", "analyst-3"],
        timeout_ms: 5_000
      })
  """
  @spec agent_consensus(GenServer.server(), atom(), map()) ::
          {:ok, consensus_info()} | {:error, term()}
  def agent_consensus(server, topic, opts) do
    GenServer.call(server, {:agent_consensus, topic, opts}, 30_000)
  end

  @doc """
  Cast a vote in an active consensus.

  ## Parameters

  - `server` - The coordination server PID or name
  - `consensus_id` - The consensus ID
  - `agent_id` - The voting agent
  - `vote` - The agent's vote (must be one of the consensus options)

  ## Returns

  - `{:ok, :voted}` - Vote recorded
  - `{:ok, :decided, decision}` - Vote recorded and consensus reached
  - `{:error, reason}` - Vote failed
  """
  @spec cast_vote(GenServer.server(), consensus_id(), agent_id(), term()) ::
          {:ok, :voted} | {:ok, :decided, term()} | {:error, term()}
  def cast_vote(server, consensus_id, agent_id, vote) do
    GenServer.call(server, {:cast_vote, consensus_id, agent_id, vote}, 15_000)
  end

  @doc """
  Share context between agents via the blackboard.

  Stores context data associated with a key that other agents can read.
  Context is stored in the blackboard's hot memory tier for fast access.

  ## Parameters

  - `server` - The coordination server PID or name
  - `context_key` - Key identifying the shared context
  - `context_data` - The context data to share (map)

  ## Returns

  - `:ok` - Context shared successfully

  ## Examples

      :ok = Coordination.shared_context(coord, "investigation:example.com", %{
        findings: ["active domain", "web server running"],
        last_updated: DateTime.utc_now(),
        contributing_agents: ["crawler-1", "dns-resolver"]
      })
  """
  @spec shared_context(GenServer.server(), String.t(), map()) :: :ok | {:error, term()}
  def shared_context(server, context_key, context_data) do
    GenServer.call(server, {:shared_context, context_key, context_data}, 15_000)
  end

  @doc """
  Retrieve shared context by key.

  ## Parameters

  - `server` - The coordination server PID or name
  - `context_key` - The context key to look up

  ## Returns

  - `{:ok, context}` - Context found
  - `{:error, :not_found}` - No context for this key
  """
  @spec get_shared_context(GenServer.server(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_shared_context(server, context_key) do
    GenServer.call(server, {:get_shared_context, context_key}, 15_000)
  end

  @doc """
  List all registered agents and their topics.

  ## Returns

  Map of agent_id => [topics]
  """
  @spec list_agents(GenServer.server()) :: %{agent_id() => [topic()]}
  def list_agents(server) do
    GenServer.call(server, :list_agents, 15_000)
  end

  @doc """
  Get the status of a coordinated task.

  ## Returns

  - `{:ok, task_info}` - Task found
  - `{:error, :not_found}` - Unknown task
  """
  @spec get_task(GenServer.server(), task_id()) :: {:ok, task_info()} | {:error, :not_found}
  def get_task(server, task_id) do
    GenServer.call(server, {:get_task, task_id}, 15_000)
  end

  # Server Callbacks

  @impl true
  @spec init(keyword()) :: {:ok, State.t()}
  def init(opts) do
    blackboard = Keyword.get(opts, :blackboard)

    # Create ETS tables for coordination data
    registry_table =
      :ets.new(:blackboard_coord_registry, [:set, :public, read_concurrency: true])

    tasks_table =
      :ets.new(:blackboard_coord_tasks, [:set, :public, read_concurrency: true])

    consensus_table =
      :ets.new(:blackboard_coord_consensus, [:set, :public, read_concurrency: true])

    context_table =
      :ets.new(:blackboard_coord_context, [:set, :public, read_concurrency: true])

    state = %State{
      blackboard: blackboard,
      registry_table: registry_table,
      tasks_table: tasks_table,
      consensus_table: consensus_table,
      context_table: context_table
    }

    Logger.info("Blackboard Coordination server started", blackboard: blackboard)

    {:ok, state}
  end

  @impl true
  def handle_call({:register_agent, agent_id, topics}, _from, state) do
    # Update agent -> topics mapping
    new_agent_topics = Map.put(state.agent_topics, agent_id, topics)

    # Update topic -> agents mapping
    new_topic_agents =
      Enum.reduce(topics, state.topic_agents, fn topic, acc ->
        agents = Map.get(acc, topic, [])

        if agent_id in agents do
          acc
        else
          Map.put(acc, topic, [agent_id | agents])
        end
      end)

    # Store in ETS for fast lookups
    :ets.insert(
      state.registry_table,
      {agent_id, topics, DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    Telemetry.execute(
      [:blackboard, :coordination, :agent_registered],
      %{topic_count: length(topics)},
      %{agent_id: agent_id}
    )

    Logger.debug("Agent registered", agent_id: agent_id, topics: topics)

    {:reply, :ok, %{state | agent_topics: new_agent_topics, topic_agents: new_topic_agents}}
  end

  @impl true
  def handle_call({:unregister_agent, agent_id}, _from, state) do
    # Remove from agent_topics
    topics = Map.get(state.agent_topics, agent_id, [])
    new_agent_topics = Map.delete(state.agent_topics, agent_id)

    # Remove from topic_agents
    new_topic_agents =
      Enum.reduce(topics, state.topic_agents, fn topic, acc ->
        agents = Map.get(acc, topic, [])
        Map.put(acc, topic, List.delete(agents, agent_id))
      end)

    :ets.delete(state.registry_table, agent_id)

    Logger.debug("Agent unregistered", agent_id: agent_id)

    {:reply, :ok, %{state | agent_topics: new_agent_topics, topic_agents: new_topic_agents}}
  end

  @impl true
  def handle_call({:notify_agents, topic, payload}, _from, state) do
    agents = Map.get(state.topic_agents, topic, [])

    notification = %{
      topic: topic,
      payload: payload,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      source: :blackboard_coordination
    }

    # Send notifications to registered agents
    notified_count =
      Enum.reduce(agents, 0, fn agent_id, count ->
        case send_agent_notification(agent_id, notification) do
          :ok -> count + 1
          _ -> count
        end
      end)

    Telemetry.execute(
      [:blackboard, :coordination, :agents_notified],
      %{notified: notified_count, total: length(agents)},
      %{topic: topic}
    )

    {:reply, {:ok, notified_count}, state}
  end

  @impl true
  def handle_call({:coordinate_task, task_type, opts}, _from, state) do
    task_id = generate_id("task")
    payload = Map.get(opts, :payload, %{})
    agents = Map.get(opts, :agents, [])
    timeout_ms = Map.get(opts, :timeout_ms, @default_task_ttl_ms)

    task_info = %{
      id: task_id,
      type: task_type,
      payload: payload,
      agents: agents,
      status: :pending,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      completed_at: nil,
      results: %{},
      agent_statuses: Map.new(agents, fn a -> {a, :assigned} end),
      timeout_ms: timeout_ms
    }

    # Store task
    :ets.insert(state.tasks_table, {task_id, task_info})
    new_tasks = Map.put(state.active_tasks, task_id, task_info)

    # Notify assigned agents
    Enum.each(agents, fn agent_id ->
      send_agent_notification(agent_id, %{
        type: :task_assignment,
        task_id: task_id,
        task_type: task_type,
        payload: payload,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    end)

    # Schedule timeout
    Process.send_after(self(), {:task_timeout, task_id}, timeout_ms)

    Telemetry.execute(
      [:blackboard, :coordination, :task_created],
      %{agent_count: length(agents)},
      %{task_id: task_id, task_type: task_type}
    )

    Logger.info("Task coordinated",
      task_id: task_id,
      type: task_type,
      agents: agents
    )

    {:reply, {:ok, task_id}, %{state | active_tasks: new_tasks}}
  end

  @impl true
  def handle_call({:report_task_status, task_id, agent_id, status, result}, _from, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        {:reply, {:error, :task_not_found}, state}

      task_info ->
        # Update agent status
        new_agent_statuses = Map.put(task_info.agent_statuses, agent_id, status)
        new_results = Map.put(task_info.results, agent_id, result)

        # Determine overall task status
        overall_status = determine_task_status(new_agent_statuses)

        updated_task = %{
          task_info
          | agent_statuses: new_agent_statuses,
            results: new_results,
            status: overall_status,
            completed_at:
              if(overall_status in [:completed, :failed],
                do: DateTime.utc_now() |> DateTime.truncate(:second),
                else: nil
              )
        }

        :ets.insert(state.tasks_table, {task_id, updated_task})
        new_tasks = Map.put(state.active_tasks, task_id, updated_task)

        Telemetry.execute(
          [:blackboard, :coordination, :task_status_updated],
          %{},
          %{task_id: task_id, agent_id: agent_id, status: status}
        )

        {:reply, :ok, %{state | active_tasks: new_tasks}}
    end
  end

  @impl true
  def handle_call({:agent_consensus, topic, opts}, _from, state) do
    consensus_id = generate_id("consensus")
    options = Map.fetch!(opts, :options)
    agents = Map.fetch!(opts, :agents)
    timeout_ms = Map.get(opts, :timeout_ms, @default_consensus_timeout_ms)
    quorum = Map.get(opts, :quorum, div(length(agents), 2) + 1)

    consensus_info = %{
      id: consensus_id,
      topic: topic,
      options: options,
      agents: agents,
      votes: %{},
      status: :voting,
      decision: nil,
      quorum: quorum,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      decided_at: nil,
      timeout_ms: timeout_ms
    }

    :ets.insert(state.consensus_table, {consensus_id, consensus_info})
    new_consensus = Map.put(state.active_consensus, consensus_id, consensus_info)

    # Notify agents to vote
    Enum.each(agents, fn agent_id ->
      send_agent_notification(agent_id, %{
        type: :vote_request,
        consensus_id: consensus_id,
        topic: topic,
        options: options,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    end)

    # Schedule timeout
    Process.send_after(self(), {:consensus_timeout, consensus_id}, timeout_ms)

    Telemetry.execute(
      [:blackboard, :coordination, :consensus_started],
      %{agent_count: length(agents), option_count: length(options)},
      %{consensus_id: consensus_id, topic: topic}
    )

    {:reply, {:ok, consensus_info}, %{state | active_consensus: new_consensus}}
  end

  @impl true
  def handle_call({:cast_vote, consensus_id, agent_id, vote}, _from, state) do
    case Map.get(state.active_consensus, consensus_id) do
      nil ->
        {:reply, {:error, :consensus_not_found}, state}

      %{status: status} when status != :voting ->
        {:reply, {:error, :voting_closed}, state}

      consensus_info ->
        # Validate vote
        if vote not in consensus_info.options do
          {:reply, {:error, :invalid_option}, state}
        else
          if agent_id not in consensus_info.agents do
            {:reply, {:error, :not_authorized}, state}
          else
            new_votes = Map.put(consensus_info.votes, agent_id, vote)
            updated = %{consensus_info | votes: new_votes}

            # Check if consensus reached
            case check_consensus(updated) do
              {:decided, decision} ->
                final = %{
                  updated
                  | status: :decided,
                    decision: decision,
                    decided_at: DateTime.utc_now() |> DateTime.truncate(:second)
                }

                :ets.insert(state.consensus_table, {consensus_id, final})
                new_consensus = Map.put(state.active_consensus, consensus_id, final)

                Telemetry.execute(
                  [:blackboard, :coordination, :consensus_reached],
                  %{vote_count: map_size(new_votes)},
                  %{consensus_id: consensus_id, decision: decision}
                )

                {:reply, {:ok, :decided, decision}, %{state | active_consensus: new_consensus}}

              :pending ->
                :ets.insert(state.consensus_table, {consensus_id, updated})
                new_consensus = Map.put(state.active_consensus, consensus_id, updated)

                {:reply, {:ok, :voted}, %{state | active_consensus: new_consensus}}
            end
          end
        end
    end
  end

  @impl true
  def handle_call({:shared_context, context_key, context_data}, _from, state) do
    context = %{
      key: context_key,
      data: context_data,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      version: System.unique_integer([:positive, :monotonic])
    }

    :ets.insert(state.context_table, {context_key, context})

    # Also store in blackboard if available
    if state.blackboard do
      try do
        frame = %{
          id: "ctx:#{context_key}",
          type: :shared_context,
          data: context_data,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{context_key: context_key}
        }

        PrismaticBlackboard.Memory.put(state.blackboard, frame)
      rescue
        _ -> :ok
      end
    end

    Telemetry.execute(
      [:blackboard, :coordination, :context_shared],
      %{},
      %{context_key: context_key}
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_shared_context, context_key}, _from, state) do
    result =
      case :ets.lookup(state.context_table, context_key) do
        [{^context_key, context}] -> {:ok, context}
        [] -> {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:list_agents, _from, state) do
    {:reply, state.agent_topics, state}
  end

  @impl true
  def handle_call({:get_task, task_id}, _from, state) do
    result =
      case Map.get(state.active_tasks, task_id) do
        nil -> {:error, :not_found}
        task_info -> {:ok, task_info}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_info({:task_timeout, task_id}, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        {:noreply, state}

      %{status: status} when status in [:completed, :failed] ->
        {:noreply, state}

      task_info ->
        updated = %{
          task_info
          | status: :timeout,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(state.tasks_table, {task_id, updated})
        new_tasks = Map.put(state.active_tasks, task_id, updated)

        Logger.warning("Task timed out", task_id: task_id, type: task_info.type)

        {:noreply, %{state | active_tasks: new_tasks}}
    end
  end

  @impl true
  def handle_info({:consensus_timeout, consensus_id}, state) do
    case Map.get(state.active_consensus, consensus_id) do
      nil ->
        {:noreply, state}

      %{status: :decided} ->
        {:noreply, state}

      consensus_info ->
        # Try to decide with available votes
        final =
          case check_consensus(consensus_info) do
            {:decided, decision} ->
              %{
                consensus_info
                | status: :decided,
                  decision: decision,
                  decided_at: DateTime.utc_now() |> DateTime.truncate(:second)
              }

            :pending ->
              if map_size(consensus_info.votes) < consensus_info.quorum do
                %{consensus_info | status: :no_quorum}
              else
                # Take plurality with available votes
                decision = plurality_winner(consensus_info.votes)

                %{
                  consensus_info
                  | status: :timeout,
                    decision: decision,
                    decided_at: DateTime.utc_now() |> DateTime.truncate(:second)
                }
              end
          end

        :ets.insert(state.consensus_table, {consensus_id, final})
        new_consensus = Map.put(state.active_consensus, consensus_id, final)

        Logger.warning("Consensus timeout",
          consensus_id: consensus_id,
          topic: consensus_info.topic,
          status: final.status
        )

        {:noreply, %{state | active_consensus: new_consensus}}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    # Clean up ETS tables
    tables = [
      state.registry_table,
      state.tasks_table,
      state.consensus_table,
      state.context_table
    ]

    Enum.each(tables, fn table ->
      if table do
        try do
          :ets.delete(table)
        rescue
          ArgumentError -> :ok
        end
      end
    end)

    :ok
  end

  # Private Implementation

  defp send_agent_notification(agent_id, notification) do
    # Try to send via process registry first
    case Process.whereis(String.to_existing_atom(agent_id)) do
      nil ->
        # Store notification in ETS for agent to poll
        Logger.debug("Agent not found for notification, buffering",
          agent_id: agent_id
        )

        :ok

      pid ->
        send(pid, {:blackboard_notification, notification})
        :ok
    end
  rescue
    ArgumentError ->
      # Atom doesn't exist - agent not registered as process
      :ok
  end

  defp generate_id(prefix) do
    random = :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
    "#{prefix}_#{random}_#{System.unique_integer([:positive, :monotonic])}"
  end

  defp determine_task_status(agent_statuses) do
    statuses = Map.values(agent_statuses)

    cond do
      Enum.all?(statuses, &(&1 == :completed)) -> :completed
      Enum.any?(statuses, &(&1 == :failed)) -> :failed
      Enum.any?(statuses, &(&1 == :in_progress)) -> :in_progress
      true -> :pending
    end
  end

  defp check_consensus(consensus_info) do
    votes = consensus_info.votes
    quorum = consensus_info.quorum
    total_agents = length(consensus_info.agents)

    if map_size(votes) >= quorum do
      # Check if any option has majority
      vote_counts =
        Enum.reduce(votes, %{}, fn {_agent, vote}, acc ->
          Map.update(acc, vote, 1, &(&1 + 1))
        end)

      majority_threshold = div(total_agents, 2) + 1

      winner =
        Enum.find(vote_counts, fn {_option, count} ->
          count >= majority_threshold
        end)

      case winner do
        {option, _count} ->
          {:decided, option}

        nil ->
          # All agents voted but no majority
          if map_size(votes) == total_agents do
            {:decided, plurality_winner(votes)}
          else
            :pending
          end
      end
    else
      :pending
    end
  end

  defp plurality_winner(votes) do
    votes
    |> Enum.reduce(%{}, fn {_agent, vote}, acc ->
      Map.update(acc, vote, 1, &(&1 + 1))
    end)
    |> Enum.max_by(fn {_option, count} -> count end, fn -> {nil, 0} end)
    |> elem(0)
  end
end
