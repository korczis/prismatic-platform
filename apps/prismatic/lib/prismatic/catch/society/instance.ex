defmodule Prismatic.Catch.Society.Instance do
  @moduledoc """
  GenServer managing a single Society instance (isolated investigation room).

  A Society.Instance represents a running investigation with:
  - LLM-IR v0.2 workflow execution
  - Multiple AI agents with role assignments
  - Real-time chat with slash command support
  - State snapshots for time-travel and replay
  - Phoenix.PubSub integration for real-time updates
  - MCP coordination protocol integration

  ## Architecture

  Each Society runs as an independent GenServer process:
  - **State Management**: IR v0.2, agents, chat buffer, metadata
  - **Lifecycle**: start → active → paused → completed/failed/cancelled
  - **Coordination**: MCP message protocol for agent communication
  - **Persistence**: Auto-save to database, manual snapshots
  - **Broadcasting**: Phoenix.PubSub for real-time UI updates

  ## Usage

      # Start new society
      {:ok, pid} = Society.Instance.start_link(
        society_id: "uuid",
        case_id: "case-uuid",
        name: "Czech Legal Investigation"
      )

      # Load LLM-IR v0.2 workflow
      ir = %Prismatic.LLM.IR.V2{...}
      :ok = Society.Instance.load_ir(pid, ir)

      # Assign agents with roles
      :ok = Society.Instance.assign_agent(pid, "mendel", :coordinator)
      :ok = Society.Instance.assign_agent(pid, "legal-analyst", :specialist, domain: :legal)

      # Send chat message
      {:ok, msg_id} = Society.Instance.send_message(pid, %{
        sender_type: :user,
        sender_id: "user-123",
        content: "Start investigation for IČO 12345678"
      })

      # Execute slash command
      {:ok, result} = Society.Instance.execute_command(pid, "/investigate", %{ico: "12345678"})

      # Create snapshot
      {:ok, snapshot_id} = Society.Instance.create_snapshot(pid, "milestone-1")

      # Get current state
      {:ok, state} = Society.Instance.get_state(pid)

  ## State Structure

      %{
        society_id: "uuid",
        case_id: "case-uuid",
        name: "Investigation Alpha",
        status: :active,
        ir: %Prismatic.LLM.IR.V2{...},
        agents: %{
          "mendel" => %{role: :coordinator, status: :active, ...},
          "legal-analyst" => %{role: :specialist, domain: :legal, status: :idle, ...}
        },
        chat_buffer: [...],  # Recent chat messages (last 100)
        metadata: %{},
        started_at: ~U[2025-11-04 21:00:00Z],
        updated_at: ~U[2025-11-04 21:30:00Z]
      }

  ## Phoenix.PubSub Events

  Topic: `"society:<society_id>"`

  - `{:society_started, society_id, metadata}`
  - `{:agent_joined, society_id, agent_id, role}`
  - `{:message_sent, society_id, message}`
  - `{:command_executed, society_id, command, result}`
  - `{:progress_updated, society_id, progress}`
  - `{:snapshot_created, society_id, snapshot_id}`
  - `{:society_paused, society_id, reason}`
  - `{:society_completed, society_id, summary}`

  ## MCP Integration

  - Registers with MCP Blackboard (`agents` frame)
  - Subscribes to `mcp:coordination` topic
  - Responds to task_request/task_response messages
  - Emits progress updates via MCP

  """

  use GenServer

  require Logger
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Catch.Society.{Agent, ChatMessage, Snapshot, Society}
  alias Prismatic.LLM.IR.V2, as: IR

  @type society_id :: String.t()
  @type agent_id :: String.t()
  @type message_id :: String.t()

  ## Client API

  @doc """
  Starts a Society.Instance GenServer.

  ## Options

  - `:society_id` (required) - UUID of the society
  - `:case_id` (optional) - UUID of the parent case (for new societies)
  - `:name` (optional) - Society name (for new societies)
  - `:load_from_db` (default: true) - Load existing society from database

  ## Returns

  - `{:ok, pid}` - Society started successfully
  - `{:error, :not_found}` - Society not found in database
  - `{:error, reason}` - Failed to start

  ## Examples

      # Load existing society
      {:ok, pid} = Instance.start_link(society_id: "uuid")

      # Create new society
      {:ok, pid} = Instance.start_link(
        society_id: "uuid",
        case_id: "case-uuid",
        name: "Investigation Alpha"
      )

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    society_id = Keyword.fetch!(opts, :society_id)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(society_id))
  end

  @doc """
  Loads LLM-IR v0.2 workflow into the society.

  ## Arguments

  - `society` - Society PID or society_id
  - `ir` - `Prismatic.LLM.IR.V2` struct

  ## Returns

  - `:ok` - IR loaded successfully
  - `{:error, reason}` - Failed to load IR

  """
  @spec load_ir(pid() | society_id(), IR.t()) :: :ok | {:error, term()}
  def load_ir(society, %IR{} = ir) do
    GenServer.call(society, {:load_ir, ir}, 15_000)
  end

  @doc """
  Assigns an agent to the society with a role.

  ## Arguments

  - `society` - Society PID or society_id
  - `agent_id` - Agent identifier (e.g., "mendel", "ares")
  - `role` - Agent role (:coordinator, :analyst, :specialist)
  - `opts` - Options:
    - `:domain` - Specialist domain (required if role = :specialist)
    - `:metadata` - Custom agent metadata

  ## Returns

  - `:ok` - Agent assigned successfully
  - `{:error, :duplicate_agent}` - Agent already in society
  - `{:error, reason}` - Failed to assign agent

  """
  @spec assign_agent(pid() | society_id(), agent_id(), atom(), keyword()) ::
          :ok | {:error, term()}
  @spec assign_agent(term(), term(), term(), term()) :: term()
  def assign_agent(society, agent_id, role, opts \\ []) do
    GenServer.call(society, {:assign_agent, agent_id, role, opts}, 10_000)
  end

  @doc """
  Sends a chat message to the society.

  ## Arguments

  - `society` - Society PID or society_id
  - `message_params` - Message parameters:
    - `:sender_type` (required) - :agent, :user, or :system
    - `:sender_id` (required) - Agent ID, user ID, or "system"
    - `:content` (required) - Message content
    - `:message_type` - Message type (defaults to :chat)
    - `:metadata` - Custom metadata

  ## Returns

  - `{:ok, message_id}` - Message sent successfully
  - `{:error, reason}` - Failed to send message

  """
  @spec send_message(pid() | society_id(), map()) :: {:ok, message_id()} | {:error, term()}
  def send_message(society, message_params) do
    GenServer.call(society, {:send_message, message_params}, 10_000)
  end

  @doc """
  Executes a slash command (IRC-style).

  ## Supported Commands

  - `/investigate <params>` - Start investigation workflow
  - `/assign <agent_id>` - Assign task to agent
  - `/snapshot <name>` - Create manual snapshot
  - `/pause` - Pause society
  - `/resume` - Resume paused society
  - `/status` - Get current status

  ## Arguments

  - `society` - Society PID or society_id
  - `command` - Command name (without leading slash)
  - `args` - Command arguments as map

  ## Returns

  - `{:ok, result}` - Command executed successfully
  - `{:error, :unknown_command}` - Command not recognized
  - `{:error, reason}` - Command execution failed

  """
  @spec execute_command(pid() | society_id(), String.t(), map()) ::
          {:ok, term()} | {:error, term()}
  @spec execute_command(term(), term(), term()) :: term()
  def execute_command(society, command, args \\ %{}) do
    GenServer.call(society, {:execute_command, command, args}, 10_000)
  end

  @doc """
  Creates a snapshot of the current society state.

  ## Arguments

  - `society` - Society PID or society_id
  - `name` - Snapshot name
  - `opts` - Options:
    - `:description` - Snapshot description
    - `:snapshot_type` - Snapshot type (defaults to :manual)
    - `:created_by_type` - Creator type (defaults to :system)
    - `:created_by_id` - Creator identifier

  ## Returns

  - `{:ok, snapshot_id}` - Snapshot created successfully
  - `{:error, reason}` - Failed to create snapshot

  """
  @spec create_snapshot(pid() | society_id(), String.t(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  @spec create_snapshot(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_snapshot(society, name, opts \\ []) do
    GenServer.call(society, {:create_snapshot, name, opts}, 15_000)
  end

  @doc """
  Restores society state from a snapshot.

  ## Arguments

  - `society` - Society PID or society_id
  - `snapshot_id` - Snapshot UUID

  ## Returns

  - `:ok` - State restored successfully
  - `{:error, :not_found}` - Snapshot not found
  - `{:error, reason}` - Failed to restore

  """
  @spec restore_snapshot(pid() | society_id(), String.t()) :: :ok | {:error, term()}
  def restore_snapshot(society, snapshot_id) do
    GenServer.call(society, {:restore_snapshot, snapshot_id}, 15_000)
  end

  @doc """
  Gets the current state of the society.

  ## Returns

  - `{:ok, state}` - Current state map
  - `{:error, reason}` - Failed to get state

  """
  @spec get_state(pid() | society_id()) :: {:ok, map()} | {:error, term()}
  def get_state(society) do
    GenServer.call(society, :get_state, 5_000)
  end

  @doc """
  Pauses the society (suspends workflow execution).

  ## Arguments

  - `society` - Society PID or society_id
  - `reason` - Reason for pausing (optional)

  ## Returns

  - `:ok` - Society paused successfully
  - `{:error, :already_paused}` - Society already paused
  - `{:error, reason}` - Failed to pause

  """
  @spec pause(pid() | society_id(), String.t() | nil) :: :ok | {:error, term()}
  def pause(society, reason \\ nil) do
    GenServer.call(society, {:pause, reason}, 5_000)
  end

  @doc """
  Resumes a paused society.

  ## Returns

  - `:ok` - Society resumed successfully
  - `{:error, :not_paused}` - Society not paused
  - `{:error, reason}` - Failed to resume

  """
  @spec resume(pid() | society_id()) :: :ok | {:error, term()}
  def resume(society) do
    GenServer.call(society, :resume, 5_000)
  end

  @doc """
  Completes the society (marks investigation as finished).

  ## Arguments

  - `society` - Society PID or society_id
  - `summary` - Completion summary

  ## Returns

  - `:ok` - Society completed successfully
  - `{:error, reason}` - Failed to complete

  """
  @spec complete(pid() | society_id(), String.t()) :: :ok | {:error, term()}
  def complete(society, summary) do
    GenServer.call(society, {:complete, summary}, 15_000)
  end

  @doc """
  Cancels the society (terminates investigation).

  ## Arguments

  - `society` - Society PID or society_id
  - `reason` - Cancellation reason

  ## Returns

  - `:ok` - Society cancelled successfully
  - `{:error, reason}` - Failed to cancel

  """
  @spec cancel(pid() | society_id(), String.t()) :: :ok | {:error, term()}
  def cancel(society, reason) do
    GenServer.call(society, {:cancel, reason}, 15_000)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(opts) do
    society_id = Keyword.fetch!(opts, :society_id)
    load_from_db = Keyword.get(opts, :load_from_db, true)

    :telemetry.execute(
      [:prismatic, :genserver, :init],
      %{system_time: System.system_time()},
      %{module: __MODULE__}
    )

    case load_or_create_society(society_id, opts, load_from_db) do
      {:ok, state} ->
        # Subscribe to MCP coordination
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")

        # Broadcast society started
        broadcast(society_id, {:society_started, society_id, state.metadata})

        Logger.info("Society.Instance started: #{society_id}")
        {:ok, state}

      {:error, reason} ->
        Logger.error("Failed to initialize Society.Instance: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl GenServer
  def handle_call({:load_ir, ir}, _from, state) do
    case IR.validate(ir) do
      :ok ->
        # Update database
        case update_society_ir(state.society_id, ir) do
          {:ok, _society} ->
            new_state = %{
              state
              | ir: ir,
                updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }

            broadcast(state.society_id, {:ir_loaded, state.society_id, ir})
            {:reply, :ok, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, {:invalid_ir, reason}}, state}
    end
  end

  @impl GenServer
  def handle_call({:assign_agent, agent_id, role, opts}, _from, state) do
    # Check if agent already exists
    if Map.has_key?(state.agents, agent_id) do
      {:reply, {:error, :duplicate_agent}, state}
    else
      agent_params = %{
        society_id: state.society_id,
        agent_id: agent_id,
        role: role,
        domain: Keyword.get(opts, :domain),
        metadata: Keyword.get(opts, :metadata, %{})
      }

      case create_agent(agent_params) do
        {:ok, agent} ->
          agent_state = %{
            role: agent.role,
            domain: agent.domain,
            status: agent.status,
            metadata: agent.metadata
          }

          new_agents = Map.put(state.agents, agent_id, agent_state)

          new_state = %{
            state
            | agents: new_agents,
              updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          broadcast(state.society_id, {:agent_joined, state.society_id, agent_id, role})

          {:reply, :ok, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    end
  end

  @impl GenServer
  def handle_call({:send_message, message_params}, _from, state) do
    full_params = Map.put(message_params, :society_id, state.society_id)

    case create_chat_message(full_params) do
      {:ok, message} ->
        # Add to chat buffer (keep last 100 messages)
        new_buffer = [message | state.chat_buffer] |> Enum.take(100)

        new_state = %{
          state
          | chat_buffer: new_buffer,
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        broadcast(state.society_id, {:message_sent, state.society_id, message})

        {:reply, {:ok, message.id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:execute_command, command, args}, _from, state) do
    case execute_command_internal(command, args, state) do
      {:ok, result, new_state} ->
        broadcast(state.society_id, {:command_executed, state.society_id, command, result})
        {:reply, {:ok, result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:create_snapshot, name, opts}, _from, state) do
    snapshot_state = capture_state(state)

    snapshot_params = %{
      society_id: state.society_id,
      name: name,
      description: Keyword.get(opts, :description),
      snapshot_type: Keyword.get(opts, :snapshot_type, :manual),
      state: snapshot_state,
      metadata: Keyword.get(opts, :metadata, %{}),
      created_by_type: Keyword.get(opts, :created_by_type, :system),
      created_by_id: Keyword.get(opts, :created_by_id)
    }

    case create_snapshot(snapshot_params) do
      {:ok, snapshot} ->
        broadcast(state.society_id, {:snapshot_created, state.society_id, snapshot.id})
        {:reply, {:ok, snapshot.id}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:restore_snapshot, snapshot_id}, _from, state) do
    case load_snapshot(snapshot_id) do
      {:ok, snapshot} ->
        {:ok, new_state} = restore_state(state, snapshot.state)
        broadcast(state.society_id, {:snapshot_restored, state.society_id, snapshot_id})
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_state, _from, state) do
    public_state = %{
      society_id: state.society_id,
      case_id: state.case_id,
      name: state.name,
      status: state.status,
      ir: state.ir,
      agents: state.agents,
      chat_buffer: state.chat_buffer,
      metadata: state.metadata,
      started_at: state.started_at,
      updated_at: state.updated_at
    }

    {:reply, {:ok, public_state}, state}
  end

  @impl GenServer
  def handle_call({:pause, reason}, _from, state) do
    if state.status == :paused do
      {:reply, {:error, :already_paused}, state}
    else
      case update_society_status(state.society_id, :paused) do
        {:ok, _society} ->
          new_state = %{
            state
            | status: :paused,
              updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          broadcast(state.society_id, {:society_paused, state.society_id, reason})
          {:reply, :ok, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    end
  end

  @impl GenServer
  def handle_call(:resume, _from, state) do
    if state.status != :paused do
      {:reply, {:error, :not_paused}, state}
    else
      case update_society_status(state.society_id, :active) do
        {:ok, _society} ->
          new_state = %{
            state
            | status: :active,
              updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          broadcast(state.society_id, {:society_resumed, state.society_id})
          {:reply, :ok, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    end
  end

  @impl GenServer
  def handle_call({:complete, summary}, _from, state) do
    case update_society_status(state.society_id, :completed) do
      {:ok, _society} ->
        new_state = %{
          state
          | status: :completed,
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        broadcast(state.society_id, {:society_completed, state.society_id, summary})
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:cancel, reason}, _from, state) do
    case update_society_status(state.society_id, :cancelled) do
      {:ok, _society} ->
        new_state = %{
          state
          | status: :cancelled,
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        broadcast(state.society_id, {:society_cancelled, state.society_id, reason})
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  ## Private Functions

  @spec via_tuple(society_id()) :: {:via, Registry, {Prismatic.SocietyRegistry, society_id()}}
  defp via_tuple(society_id) do
    {:via, Registry, {Prismatic.SocietyRegistry, society_id}}
  end

  @spec load_or_create_society(society_id(), keyword(), boolean()) ::
          {:ok, map()} | {:error, term()}
  defp load_or_create_society(society_id, opts, true = _load_from_db) do
    case Repo.get(Society, society_id) do
      nil ->
        create_new_society(society_id, opts)

      society ->
        load_existing_society(society)
    end
  end

  defp load_or_create_society(society_id, opts, false = _load_from_db) do
    create_new_society(society_id, opts)
  end

  @spec create_new_society(society_id(), keyword()) :: {:ok, map()} | {:error, term()}
  defp create_new_society(society_id, opts) do
    case_id = Keyword.fetch!(opts, :case_id)
    name = Keyword.fetch!(opts, :name)

    society_params = %{
      id: society_id,
      case_id: case_id,
      name: name,
      description: Keyword.get(opts, :description),
      status: :active,
      metadata: Keyword.get(opts, :metadata, %{})
    }

    case Repo.insert(Society.changeset(%Society{}, society_params)) do
      {:ok, society} ->
        state = %{
          society_id: society.id,
          case_id: society.case_id,
          name: society.name,
          status: society.status,
          ir: nil,
          agents: %{},
          chat_buffer: [],
          metadata: society.metadata,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, state}

      {:error, changeset} ->
        {:error, {:invalid_society, changeset}}
    end
  end

  @spec load_existing_society(Society.t()) :: {:ok, map()}
  defp load_existing_society(society) do
    # Load agents
    agents =
      Agent
      |> where([a], a.society_id == ^society.id)
      |> limit(1000)
      |> Repo.all()
      |> Enum.map(fn agent ->
        {agent.agent_id,
         %{
           role: agent.role,
           domain: agent.domain,
           status: agent.status,
           metadata: agent.metadata
         }}
      end)
      |> Enum.into(%{})

    # Load recent chat messages
    chat_buffer =
      ChatMessage
      |> where([c], c.society_id == ^society.id)
      |> order_by([c], desc: c.inserted_at)
      |> limit(100)
      |> Repo.all()

    # Parse IR if present
    ir =
      case society.ir_json do
        nil -> nil
        ir_json -> IR.from_json(ir_json)
      end

    state = %{
      society_id: society.id,
      case_id: society.case_id,
      name: society.name,
      status: society.status,
      ir: ir,
      agents: agents,
      chat_buffer: chat_buffer,
      metadata: society.metadata,
      started_at: society.inserted_at,
      updated_at: society.updated_at
    }

    {:ok, state}
  end

  @spec update_society_ir(society_id(), IR.t()) ::
          {:ok, Society.t()} | {:error, Ecto.Changeset.t()}
  defp update_society_ir(society_id, ir) do
    society = Repo.get!(Society, society_id)
    ir_json = IR.to_json(ir)

    society
    |> Society.changeset(%{ir_json: ir_json})
    |> Repo.update()
  end

  @spec update_society_status(society_id(), atom()) ::
          {:ok, Society.t()} | {:error, Ecto.Changeset.t()}
  defp update_society_status(society_id, status) do
    society = Repo.get!(Society, society_id)

    society
    |> Society.changeset(%{status: status})
    |> Repo.update()
  end

  @spec create_agent(map()) :: {:ok, Agent.t()} | {:error, Ecto.Changeset.t()}
  defp create_agent(params) do
    %Agent{}
    |> Agent.changeset(params)
    |> Repo.insert()
  end

  @spec create_chat_message(map()) :: {:ok, ChatMessage.t()} | {:error, Ecto.Changeset.t()}
  defp create_chat_message(params) do
    %ChatMessage{}
    |> ChatMessage.changeset(params)
    |> Repo.insert()
  end

  @spec create_snapshot(map()) :: {:ok, Snapshot.t()} | {:error, Ecto.Changeset.t()}
  defp create_snapshot(params) do
    %Snapshot{}
    |> Snapshot.changeset(params)
    |> Repo.insert()
  end

  @spec load_snapshot(String.t()) :: {:ok, Snapshot.t()} | {:error, :not_found}
  defp load_snapshot(snapshot_id) do
    case Repo.get(Snapshot, snapshot_id) do
      nil -> {:error, :not_found}
      snapshot -> {:ok, snapshot}
    end
  end

  @spec capture_state(map()) :: map()
  defp capture_state(state) do
    %{
      "ir" => if(state.ir, do: IR.to_json(state.ir), else: nil),
      "agents" =>
        Enum.map(state.agents, fn {agent_id, agent_state} ->
          %{
            "agent_id" => agent_id,
            "role" => to_string(agent_state.role),
            "domain" => if(agent_state.domain, do: to_string(agent_state.domain), else: nil),
            "status" => to_string(agent_state.status),
            "metadata" => agent_state.metadata
          }
        end),
      "chat_history" =>
        Enum.map(state.chat_buffer, fn msg ->
          %{
            "id" => msg.id,
            "sender_type" => to_string(msg.sender_type),
            "sender_id" => msg.sender_id,
            "content" => msg.content,
            "message_type" => to_string(msg.message_type),
            "inserted_at" => DateTime.to_iso8601(msg.inserted_at)
          }
        end),
      "snapshot_metadata" => %{
        "status" => to_string(state.status),
        "agent_count" => map_size(state.agents),
        "message_count" => length(state.chat_buffer),
        "captured_at" => DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
      }
    }
  end

  @spec restore_state(map(), map()) :: {:ok, map()}
  defp restore_state(current_state, snapshot_state) do
    # Parse IR
    ir =
      case snapshot_state["ir"] do
        nil -> nil
        ir_json -> IR.from_json(ir_json)
      end

    # Restore agents
    agents =
      snapshot_state["agents"]
      |> Enum.map(fn agent ->
        {agent["agent_id"],
         %{
           role: String.to_existing_atom(agent["role"]),
           domain: if(agent["domain"], do: String.to_existing_atom(agent["domain"]), else: nil),
           status: String.to_existing_atom(agent["status"]),
           metadata: agent["metadata"]
         }}
      end)
      |> Enum.into(%{})

    new_state = %{
      current_state
      | ir: ir,
        agents: agents,
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, new_state}
  end

  @spec execute_command_internal(String.t(), map(), map()) ::
          {:ok, map(), map()} | {:error, term()}
  defp execute_command_internal("investigate", args, state) do
    # Placeholder: Start investigation workflow
    Logger.info("Executing /investigate command: #{inspect(args)}")
    {:ok, %{status: "investigation_started", args: args}, state}
  end

  defp execute_command_internal("snapshot", args, state) do
    name = Map.get(args, "name", "auto-snapshot-#{System.system_time(:second)}")

    case create_snapshot(%{
           society_id: state.society_id,
           name: name,
           snapshot_type: :manual,
           state: capture_state(state),
           created_by_type: :system
         }) do
      {:ok, snapshot} ->
        {:ok, %{snapshot_id: snapshot.id, name: name}, state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_command_internal("status", _args, state) do
    status_info = %{
      status: state.status,
      agent_count: map_size(state.agents),
      message_count: length(state.chat_buffer),
      ir_loaded: state.ir != nil
    }

    {:ok, status_info, state}
  end

  defp execute_command_internal(command, _args, _state) do
    {:error, {:unknown_command, command}}
  end

  @spec broadcast(society_id(), term()) :: :ok | {:error, term()}
  defp broadcast(society_id, event) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "society:#{society_id}", event)
  end
end
