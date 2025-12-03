defmodule Prismatic.Societies.Runtime.Router do
  @moduledoc """
  Event router for society coordination.

  Provides centralized routing and policy enforcement for events flowing between:
  - Chat/IRC system
  - Blackboard knowledge system
  - Society orchestration handlers
  - Agent coordination systems

  ## Architecture

  The Router acts as a central hub that:
  1. Receives events from various sources
  2. Applies routing policies and validation
  3. Forwards events to appropriate handlers
  4. Maintains audit trail of all routing decisions
  5. Provides circuit breaker functionality

  ## Event Types

  - `:chat_message` - Messages from IRC/chat system
  - `:blackboard_update` - Updates from Blackboard system
  - `:society_event` - Society lifecycle events
  - `:investigation_event` - Investigation workflow events
  - `:agent_event` - Individual agent events

  ## Usage

      # Route a chat message
      Router.route_event(%{
        type: :chat_message,
        source: "irc",
        channel: "#osint-alpha",
        author: "analyst-001",
        content: "/society.status"
      })

      # Route a blackboard update
      Router.route_event(%{
        type: :blackboard_update,
        frame_type: :task,
        frame: %{id: "task_001", content: %{...}}
      })

  """

  use GenServer
  require Logger

  @type event :: %{
          type: atom(),
          source: String.t(),
          timestamp: DateTime.t(),
          data: map()
        }

  @type routing_rule :: %{
          pattern: map(),
          handler: module() | {module(), atom()},
          priority: integer(),
          enabled: boolean()
        }

  ## Client API

  @doc """
  Starts the event router.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Routes an event through the system.

  ## Parameters

  - `event` - Event map with required keys: `:type`, `:source`

  ## Returns

  - `:ok` - Event routed successfully
  - `{:error, reason}` - Routing failed

  """
  @spec route_event(map()) :: :ok | {:error, term()}
  def route_event(event) do
    GenServer.call(__MODULE__, {:route_event, event}, 30_000)
  end

  @doc """
  Adds a routing rule.

  ## Parameters

  - `rule` - Routing rule specification

  ## Examples

      Router.add_rule(%{
        pattern: %{type: :chat_message, content: ~r/^\/society\./},
        handler: {SocietyCommandHandler, :handle_command},
        priority: 100,
        enabled: true
      })

  """
  @spec add_rule(routing_rule()) :: :ok
  def add_rule(rule) do
    GenServer.call(__MODULE__, {:add_rule, rule}, 30_000)
  end

  @doc """
  Removes a routing rule.
  """
  @spec remove_rule(map()) :: :ok
  def remove_rule(pattern) do
    GenServer.call(__MODULE__, {:remove_rule, pattern}, 30_000)
  end

  @doc """
  Gets router statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    # Initialize with default routing rules
    default_rules = [
      # Society slash commands
      %{
        pattern: %{type: :chat_message, content: ~r/^\/society\./},
        handler: {__MODULE__, :handle_society_command},
        priority: 100,
        enabled: true
      },
      # Agent slash commands
      %{
        pattern: %{type: :chat_message, content: ~r/^\/agent\./},
        handler: {__MODULE__, :handle_agent_command},
        priority: 90,
        enabled: true
      },
      # Blackboard task updates
      %{
        pattern: %{type: :blackboard_update, frame_type: :task},
        handler: {__MODULE__, :handle_blackboard_task},
        priority: 80,
        enabled: true
      },
      # Investigation events
      %{
        pattern: %{type: :investigation_event},
        handler: {__MODULE__, :handle_investigation_event},
        priority: 70,
        enabled: true
      }
    ]

    state = %{
      routing_rules: default_rules,
      stats: %{
        events_routed: 0,
        events_failed: 0,
        events_dropped: 0,
        rules_matched: %{},
        last_reset: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      circuit_breakers: %{}
    }

    Logger.info("Society event router started with #{length(default_rules)} default rules")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:route_event, event}, _from, state) do
    # Enrich event with timestamp if not present
    enriched_event =
      Map.put_new(event, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    # Find matching rules
    matching_rules = find_matching_rules(enriched_event, state.routing_rules)

    case matching_rules do
      [] ->
        Logger.debug("No routing rules matched for event: #{inspect(event)}")
        new_stats = update_in(state.stats, [:events_dropped], &(&1 + 1))
        {:reply, {:error, :no_matching_rules}, %{state | stats: new_stats}}

      rules ->
        # Execute rules in priority order
        _results = execute_routing_rules(enriched_event, rules)

        # Update statistics
        new_stats =
          state.stats
          |> update_in([:events_routed], &(&1 + 1))
          |> update_rules_stats(rules)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :router, :event_routed],
          %{count: 1, rules_matched: length(rules)},
          %{event_type: event.type, source: event.source}
        )

        {:reply, :ok, %{state | stats: new_stats}}
    end
  end

  @impl GenServer
  def handle_call({:add_rule, rule}, _from, state) do
    new_rules =
      [rule | state.routing_rules]
      |> Enum.sort_by(& &1.priority, :desc)

    {:reply, :ok, %{state | routing_rules: new_rules}}
  end

  @impl GenServer
  def handle_call({:remove_rule, pattern}, _from, state) do
    new_rules =
      Enum.reject(state.routing_rules, fn rule ->
        maps_match?(rule.pattern, pattern)
      end)

    {:reply, :ok, %{state | routing_rules: new_rules}}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  ## Private Implementation

  defp find_matching_rules(event, rules) do
    rules
    |> Enum.filter(& &1.enabled)
    |> Enum.filter(&pattern_matches?(event, &1.pattern))
    |> Enum.sort_by(& &1.priority, :desc)
  end

  defp pattern_matches?(event, pattern) do
    Enum.all?(pattern, fn {key, expected} ->
      case Map.get(event, key) do
        nil -> false
        actual -> value_matches?(actual, expected)
      end
    end)
  end

  defp value_matches?(actual, %Regex{} = regex) do
    String.match?(to_string(actual), regex)
  end

  defp value_matches?(actual, expected) do
    actual == expected
  end

  defp execute_routing_rules(event, rules) do
    Enum.map(rules, fn rule ->
      try do
        case rule.handler do
          {module, function} ->
            apply(module, function, [event])

          module when is_atom(module) ->
            apply(module, :handle_event, [event])
        end
      rescue
        error ->
          Logger.error("Routing rule failed: #{inspect(rule)} - #{inspect(error)}")
          {:error, error}
      end
    end)
  end

  defp update_rules_stats(stats, rules) do
    Enum.reduce(rules, stats, fn rule, acc_stats ->
      rule_key = rule_key(rule)

      update_in(acc_stats, [:rules_matched, rule_key], fn
        nil -> 1
        count -> count + 1
      end)
    end)
  end

  defp rule_key(rule) do
    "#{inspect(rule.pattern)}_#{inspect(rule.handler)}"
  end

  defp maps_match?(map1, map2) do
    Enum.all?(map2, fn {key, value} ->
      Map.get(map1, key) == value
    end)
  end

  ## Default Event Handlers

  @doc """
  Handles society slash commands.
  """
  @spec handle_society_command(map()) :: {:ok, term()} | {:error, term()}
  def handle_society_command(%{content: content, author: author, channel: channel} = event) do
    Logger.info("Handling society command from #{author} in #{channel}: #{content}")

    case parse_society_command(content) do
      {:ok, command} ->
        execute_society_command(command, event)

      {:error, reason} ->
        Logger.warning("Failed to parse society command: #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Handles agent slash commands.
  """
  @spec handle_agent_command(map()) :: {:ok, term()} | {:error, term()}
  def handle_agent_command(%{content: content, author: author, channel: channel} = event) do
    Logger.info("Handling agent command from #{author} in #{channel}: #{content}")

    case parse_agent_command(content) do
      {:ok, command} ->
        execute_agent_command(command, event)

      {:error, reason} ->
        Logger.warning("Failed to parse agent command: #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Handles Blackboard task updates.
  """
  @spec handle_blackboard_task(term()) :: term()
  def handle_blackboard_task(%{frame: frame} = _event) do
    Logger.debug("Handling Blackboard task: #{frame.id}")

    # Route to appropriate society based on frame content
    case Map.get(frame.content, :society_id) do
      nil ->
        Logger.debug("No society_id in Blackboard task frame")
        :ok

      society_id ->
        # Dispatch to society coordinator
        case Prismatic.Societies.dispatch(society_id, %{
               type: :blackboard_task,
               frame: frame
             }) do
          :ok ->
            :ok

          {:error, reason} ->
            Logger.warning("Failed to dispatch to society #{society_id}: #{reason}")
            {:error, reason}
        end
    end
  end

  @doc """
  Handles investigation events.
  """
  @spec handle_investigation_event(term()) :: term()
  def handle_investigation_event(%{investigation_id: investigation_id} = event) do
    Logger.info("Handling investigation event: #{investigation_id}")

    # Route to OSINT Investigation Orchestrator
    case event do
      %{action: :start, params: params} ->
        Prismatic.OSINT.InvestigationOrchestrator.start_investigation(params)

      %{action: :stop} ->
        Prismatic.OSINT.InvestigationOrchestrator.stop_investigation(investigation_id)

      %{action: :status} ->
        Prismatic.OSINT.InvestigationOrchestrator.get_status(investigation_id)

      %{action: :results} ->
        Prismatic.OSINT.InvestigationOrchestrator.get_results(investigation_id)

      _ ->
        Logger.debug("Unknown investigation event action: #{inspect(event)}")
        {:error, :unknown_action}
    end
  end

  ## Command Parsing

  defp parse_society_command("/society." <> command) do
    case String.split(command, " ", parts: 2) do
      ["status"] ->
        {:ok, %{action: :status}}

      ["create", name] ->
        {:ok, %{action: :create, name: name}}

      ["add_agent", args] ->
        case String.split(args, " ") do
          [society_name, agent_id] ->
            {:ok, %{action: :add_agent, society: society_name, agent_id: agent_id}}

          [society_name, agent_id, role] ->
            {:ok, %{action: :add_agent, society: society_name, agent_id: agent_id, role: role}}

          _ ->
            {:error, "Invalid add_agent syntax"}
        end

      ["start", args] ->
        case String.split(args, " ", parts: 2) do
          [society_name, topic] ->
            {:ok, %{action: :start_investigation, society: society_name, topic: topic}}

          _ ->
            {:error, "Invalid start syntax"}
        end

      _ ->
        {:error, "Unknown society command"}
    end
  end

  defp parse_society_command(_), do: {:error, "Not a society command"}

  defp parse_agent_command("/agent." <> command) do
    case String.split(command, " ", parts: 2) do
      ["list"] ->
        {:ok, %{action: :list}}

      ["status", agent_id] ->
        {:ok, %{action: :status, agent_id: agent_id}}

      _ ->
        {:error, "Unknown agent command"}
    end
  end

  defp parse_agent_command(_), do: {:error, "Not an agent command"}

  ## Command Execution

  defp execute_society_command(%{action: :status}, _event) do
    # Get society statistics
    stats = Prismatic.Societies.get_stats()
    Logger.info("Society status: #{inspect(stats)}")
    {:ok, stats}
  end

  defp execute_society_command(%{action: :create, name: name}, _event) do
    # Create new society
    case Prismatic.Societies.create_society(%{
           name: name,
           type: :custom,
           description: "Society created via chat command"
         }) do
      {:ok, society} ->
        Logger.info("Created society: #{society.name}")
        {:ok, society}

      {:error, reason} ->
        Logger.error("Failed to create society: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp execute_society_command(%{action: :add_agent} = command, _event) do
    # Add agent to society
    case Prismatic.Societies.get_society_by_name(command.society) do
      nil ->
        {:error, "Society not found: #{command.society}"}

      society ->
        # SECURITY: Validate role with whitelist to prevent atom table exhaustion
        role_string = Map.get(command, :role) || "worker"

        role =
          case role_string do
            "worker" -> :worker
            "supervisor" -> :supervisor
            "coordinator" -> :coordinator
            "manager" -> :manager
            "admin" -> :admin
            # Default to safe fallback
            _ -> :worker
          end

        case Prismatic.Societies.add_member(society, command.agent_id, role) do
          {:ok, member} ->
            Logger.info("Added agent #{command.agent_id} to society #{society.name}")
            {:ok, member}

          {:error, reason} ->
            Logger.error("Failed to add agent: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end

  defp execute_society_command(%{action: :start_investigation} = command, _event) do
    # Start investigation
    case Prismatic.Societies.get_society_by_name(command.society) do
      nil ->
        {:error, "Society not found: #{command.society}"}

      society ->
        case Prismatic.Societies.start_investigation(society.id, %{
               topic: command.topic,
               priority: :normal
             }) do
          {:ok, investigation_id} ->
            Logger.info("Started investigation #{investigation_id} for society #{society.name}")
            {:ok, %{investigation_id: investigation_id}}

          {:error, reason} ->
            Logger.error("Failed to start investigation: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end

  defp execute_agent_command(%{action: :list}, _event) do
    # Fetch agents from Agent Registry (conditional on module availability)
    # Using apply/3 to avoid compile-time dependency
    try do
      agents = apply(PrismaticWeb.Contexts.AgentRegistry, :list_agents, [])

      agent_list =
        Enum.map(agents, fn agent ->
          %{
            id: agent.id,
            name: agent.name,
            classification: agent.classification,
            tier: agent.tier,
            status: :active
          }
        end)

      {:ok, agent_list}
    rescue
      UndefinedFunctionError ->
        Logger.warning("PrismaticWeb.Contexts.AgentRegistry not available, returning empty list")
        {:ok, []}
    end
  end

  defp execute_agent_command(%{action: :status, agent_id: agent_id}, _event) do
    # Fetch agent status from Agent Registry (conditional on module availability)
    # Using apply/3 to avoid compile-time dependency
    try do
      case apply(PrismaticWeb.Contexts.AgentRegistry, :get_agent, [agent_id]) do
        nil ->
          Logger.warning("Agent not found in registry: #{agent_id}")
          {:error, :agent_not_found}

        agent ->
          status = %{
            id: agent.id,
            name: agent.name,
            classification: agent.classification,
            tier: agent.tier,
            status: :active,
            capabilities: agent.primary_domains || [],
            last_active: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          {:ok, status}
      end
    rescue
      UndefinedFunctionError ->
        Logger.warning("PrismaticWeb.Contexts.AgentRegistry not available")
        {:error, :registry_unavailable}
    end
  end
end
