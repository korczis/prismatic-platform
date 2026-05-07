defmodule PrismaticMcp.Cooperation do
  @moduledoc """
  MCP Cooperation Framework - Deterministic Multi-Agent Coordination Protocol

  This module implements the complete MCP cooperation framework enabling deterministic
  handoffs between Claude agent instances, eliminating tool hallucinations, and providing
  full observability through Prismatic's blackboard system.

  ## Architecture

  The cooperation framework consists of:

  - **Message Envelopes**: Structured communication (Goal/Plan/Act/Result/Checkpoint/Escalation)
  - **Tool Contracts**: Schema-validated MCP tools (blackboard.write_event, fs.dump, ui.note)
  - **Role System**: Orchestrator/Specialist/Auditor with explicit delegation
  - **Turn-Taking Protocol**: Deterministic handoffs with envelope-based communication
  - **Safety Gates**: Fabrication prevention and non-blocking patterns
  - **Observability**: Full audit trail through blackboard and dump files

  ## Message Flow

      Orchestrator                Specialist                  Auditor
           │                           │                          │
           ├──Goal────────────────────>│                          │
           │                           │                          │
           │<──────────────────────Plan┤                          │
           │                           │                          │
           ├──Act──────────────────────>│                          │
           │                           │                          │
           │<────────────────────Result─┤                          │
           │                           │                          │
           ├──Checkpoint───────────────────────────────────────────>│
           │                           │                          │
           │<──────────────────────────────────────────Validation──┤
           │                           │                          │
           ├──Escalation (if needed)─────────────────────────────>│

  ## Usage

      # Initialize cooperation session
      {:ok, session} = Cooperation.init_session(%{
        orchestrator: "claude-1",
        specialists: ["claude-2", "claude-3"],
        auditor: "claude-4",
        task: "Implement authentication system"
      })

      # Send goal envelope
      {:ok, _} = Cooperation.send_envelope(session.id, :goal, %{
        from: "claude-1",
        to: "claude-2",
        payload: %{
          objective: "Implement user registration",
          constraints: ["zero warnings", "full test coverage"],
          success_criteria: ["tests pass", "server starts"]
        }
      })

      # Receive and validate plan
      {:ok, plan} = Cooperation.receive_envelope(session.id, :plan)

  ## Tool Contracts

  All MCP tools must conform to strict JSON schemas:

  - **blackboard.write_event**: Post structured events to blackboard
  - **fs.dump**: Write redacted state dumps to ~/.prismatic/logs/dumps/
  - **ui.note**: Display user-facing notifications

  ## Safety Guarantees

  - ✅ Schema validation prevents tool hallucination
  - ✅ Turn-taking prevents race conditions
  - ✅ Envelope validation ensures protocol compliance
  - ✅ Automatic retry with exponential backoff (max 2 retries)
  - ✅ Graceful degradation on failure
  - ✅ Complete audit trail through blackboard

  ## Example Session

      # 1. Orchestrator sends goal
      Cooperation.send_envelope(session_id, :goal, %{
        from: "orchestrator-1",
        to: "specialist-2",
        payload: %{objective: "Fix compilation warnings"}
      })

      # 2. Specialist responds with plan
      Cooperation.send_envelope(session_id, :plan, %{
        from: "specialist-2",
        to: "orchestrator-1",
        payload: %{
          steps: ["analyze warnings", "apply fixes", "verify zero warnings"],
          estimated_duration: "15 minutes"
        }
      })

      # 3. Orchestrator approves and sends act envelope
      Cooperation.send_envelope(session_id, :act, %{
        from: "orchestrator-1",
        to: "specialist-2",
        payload: %{approved: true, proceed: true}
      })

      # 4. Specialist executes and returns result
      Cooperation.send_envelope(session_id, :result, %{
        from: "specialist-2",
        to: "orchestrator-1",
        payload: %{
          status: :success,
          warnings_fixed: 12,
          verification: "mix compile --warnings-as-errors passed"
        }
      })

      # 5. Orchestrator sends checkpoint to auditor
      Cooperation.send_envelope(session_id, :checkpoint, %{
        from: "orchestrator-1",
        to: "auditor-3",
        payload: %{
          phase: "compilation_fixes",
          artifacts: ["lib/fixed_module.ex"],
          metrics: %{warnings_before: 12, warnings_after: 0}
        }
      })
  """

  use GenServer
  require Logger

  alias PrismaticMcp.Cooperation.{
    Envelope,
    Session,
    ToolContract,
    TurnManager,
    Validator
  }

  alias Prismatic.Blackboard

  # Prismatic.Blackboard lives in the `prismatic` umbrella app, which depends
  # on `prismatic_mcp` — adding the reverse dep would cycle. The module is
  # loaded at runtime in the same BEAM; suppress the compile-time warning
  # the same way peer modules do (see prismatic/lib/prismatic/health.ex:36).
  @compile {:no_warn_undefined, Prismatic.Blackboard}

  @type agent_id :: String.t()
  @type session_id :: String.t()
  @type envelope_type :: :goal | :plan | :act | :result | :checkpoint | :escalation
  @type role :: :orchestrator | :specialist | :auditor

  # ETS tables
  @sessions_table :cooperation_sessions
  @envelopes_table :cooperation_envelopes
  @turn_state_table :cooperation_turn_state

  ## Client API

  @doc """
  Starts the Cooperation GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initializes a new cooperation session.

  ## Parameters

  - `config` - Session configuration
    - `:orchestrator` - Agent ID of orchestrator (required)
    - `:specialists` - List of specialist agent IDs (required)
    - `:auditor` - Agent ID of auditor (optional)
    - `:task` - Task description (required)
    - `:timeout` - Session timeout in milliseconds (default: 1 hour)
    - `:retry_limit` - Maximum retries per step (default: 2)

  ## Returns

  - `{:ok, session}` - Successfully created session
  - `{:error, reason}` - Failed to create session

  ## Example

      {:ok, session} = Cooperation.init_session(%{
        orchestrator: "claude-1",
        specialists: ["claude-2", "claude-3"],
        auditor: "claude-4",
        task: "Implement MCP cooperation framework"
      })
  """
  @spec init_session(map()) :: {:ok, Session.t()} | {:error, term()}
  def init_session(config) do
    GenServer.call(__MODULE__, {:init_session, config}, 30_000)
  end

  @doc """
  Sends a message envelope within a cooperation session.

  ## Parameters

  - `session_id` - Session identifier
  - `type` - Envelope type (:goal, :plan, :act, :result, :checkpoint, :escalation)
  - `envelope_data` - Envelope payload with :from, :to, :payload keys

  ## Returns

  - `{:ok, envelope_id}` - Successfully sent envelope
  - `{:error, :not_your_turn}` - Sender doesn't have the turn
  - `{:error, :invalid_envelope}` - Envelope failed validation
  - `{:error, reason}` - Other error

  ## Example

      {:ok, envelope_id} = Cooperation.send_envelope(session_id, :goal, %{
        from: "claude-1",
        to: "claude-2",
        payload: %{objective: "Implement feature X"}
      })
  """
  @spec send_envelope(session_id(), envelope_type(), map()) ::
          {:ok, String.t()} | {:error, term()}
  @spec send_envelope(term(), term(), term()) :: term()
  def send_envelope(session_id, type, envelope_data) do
    GenServer.call(__MODULE__, {:send_envelope, session_id, type, envelope_data}, 30_000)
  end

  @doc """
  Receives the next envelope for a specific agent in a session.

  ## Parameters

  - `session_id` - Session identifier
  - `agent_id` - Agent identifier
  - `envelope_type` - Optional filter by envelope type

  ## Returns

  - `{:ok, envelope}` - Successfully received envelope
  - `{:error, :no_messages}` - No messages available
  - `{:error, reason}` - Other error

  ## Example

      {:ok, envelope} = Cooperation.receive_envelope(session_id, "claude-2", :goal)
  """
  @spec receive_envelope(session_id(), agent_id(), envelope_type() | nil) ::
          {:ok, Envelope.t()} | {:error, term()}
  @spec receive_envelope(term(), term(), term()) :: term()
  def receive_envelope(session_id, agent_id, envelope_type \\ nil) do
    GenServer.call(__MODULE__, {:receive_envelope, session_id, agent_id, envelope_type}, 30_000)
  end

  @doc """
  Gets the current session state.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, session}` - Session state
  - `{:error, :not_found}` - Session not found
  """
  @spec get_session(session_id()) :: {:ok, Session.t()} | {:error, :not_found}
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id}, 30_000)
  end

  @doc """
  Checks whose turn it is in a session.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, agent_id}` - Agent ID who has the turn
  - `{:error, :not_found}` - Session not found
  """
  @spec whose_turn(session_id()) :: {:ok, agent_id()} | {:error, :not_found}
  def whose_turn(session_id) do
    GenServer.call(__MODULE__, {:whose_turn, session_id}, 30_000)
  end

  @doc """
  Passes the turn to the next agent in the session.

  ## Parameters

  - `session_id` - Session identifier
  - `current_agent` - Current agent passing the turn
  - `next_agent` - Agent to receive the turn

  ## Returns

  - `:ok` - Successfully passed turn
  - `{:error, :not_your_turn}` - Current agent doesn't have the turn
  - `{:error, :invalid_agent}` - Next agent not in session
  """
  @spec pass_turn(session_id(), agent_id(), agent_id()) :: :ok | {:error, term()}
  def pass_turn(session_id, current_agent, next_agent) do
    GenServer.call(__MODULE__, {:pass_turn, session_id, current_agent, next_agent}, 30_000)
  end

  @doc """
  Completes a cooperation session.

  ## Parameters

  - `session_id` - Session identifier
  - `result` - Final session result

  ## Returns

  - `:ok` - Successfully completed session
  - `{:error, :not_found}` - Session not found
  """
  @spec complete_session(session_id(), map()) :: :ok | {:error, term()}
  def complete_session(session_id, result) do
    GenServer.call(__MODULE__, {:complete_session, session_id, result}, 30_000)
  end

  @doc """
  Lists all active cooperation sessions.

  ## Returns

  - List of active sessions
  """
  @spec list_sessions() :: [Session.t()]
  def list_sessions do
    GenServer.call(__MODULE__, :list_sessions, 30_000)
  end

  @doc """
  Validates a tool call against the tool contract schema.

  ## Parameters

  - `tool_name` - Name of the tool (e.g., "blackboard.write_event")
  - `args` - Tool arguments to validate

  ## Returns

  - `:ok` - Tool call is valid
  - `{:error, validation_errors}` - Tool call is invalid
  """
  @spec validate_tool_call(String.t(), map()) :: :ok | {:error, [String.t()]}
  def validate_tool_call(tool_name, args) do
    ToolContract.validate(tool_name, args)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables (idempotent - reuse if already exists)
    ensure_table(@sessions_table, [:set, :named_table, :public, read_concurrency: true])
    ensure_table(@envelopes_table, [:bag, :named_table, :public, read_concurrency: true])
    ensure_table(@turn_state_table, [:set, :named_table, :public, read_concurrency: true])

    Logger.info("MCP Cooperation framework initialized")

    state = %{
      sessions: %{},
      metrics: %{
        sessions_created: 0,
        envelopes_sent: 0,
        envelopes_received: 0,
        validation_errors: 0,
        turn_violations: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:init_session, config}, _from, state) do
    case Session.create(config) do
      {:ok, session} ->
        # Store session
        :ets.insert(@sessions_table, {session.id, session})

        # Initialize turn state (orchestrator starts)
        TurnManager.init_turn(session.id, session.orchestrator)

        # Post to blackboard
        Blackboard.post_frame(%{
          id: "cooperation_session_#{session.id}",
          type: :event,
          content: %{
            event: :session_created,
            session_id: session.id,
            orchestrator: session.orchestrator,
            specialists: session.specialists,
            task: session.task
          },
          source: "mcp_cooperation"
        })

        new_state = %{
          state
          | metrics: Map.update!(state.metrics, :sessions_created, &(&1 + 1))
        }

        {:reply, {:ok, session}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:send_envelope, session_id, type, envelope_data}, _from, state) do
    with {:ok, session} <- lookup_session(session_id),
         {:ok, _} <- TurnManager.verify_turn(session_id, envelope_data.from),
         {:ok, envelope} <- Envelope.create(type, envelope_data, session),
         :ok <- Validator.validate_envelope(envelope),
         :ok <- store_envelope(session_id, envelope),
         :ok <- broadcast_envelope(session_id, envelope) do
      # Pass turn to recipient
      TurnManager.pass_turn(session_id, envelope.from, envelope.to)

      new_state = %{
        state
        | metrics: Map.update!(state.metrics, :envelopes_sent, &(&1 + 1))
      }

      {:reply, {:ok, envelope.id}, new_state}
    else
      {:error, reason} = error ->
        Logger.warning("Failed to send envelope: #{inspect(reason)}")

        new_state =
          if reason == :not_your_turn do
            %{state | metrics: Map.update!(state.metrics, :turn_violations, &(&1 + 1))}
          else
            %{state | metrics: Map.update!(state.metrics, :validation_errors, &(&1 + 1))}
          end

        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call({:receive_envelope, session_id, agent_id, envelope_type}, _from, state) do
    envelopes =
      @envelopes_table
      |> :ets.lookup(session_id)
      |> Enum.map(fn {_session_id, envelope} -> envelope end)
      |> Enum.filter(&(&1.to == agent_id))
      |> Enum.filter(&(&1.status == :pending))
      |> then(fn envelopes ->
        if envelope_type do
          Enum.filter(envelopes, &(&1.type == envelope_type))
        else
          envelopes
        end
      end)
      |> Enum.sort_by(& &1.timestamp, {:asc, DateTime})

    case envelopes do
      [envelope | _] ->
        # Mark as received
        updated_envelope = %{
          envelope
          | status: :received,
            received_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        update_envelope(session_id, updated_envelope)

        new_state = %{
          state
          | metrics: Map.update!(state.metrics, :envelopes_received, &(&1 + 1))
        }

        {:reply, {:ok, updated_envelope}, new_state}

      [] ->
        {:reply, {:error, :no_messages}, state}
    end
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] -> {:reply, {:ok, session}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:whose_turn, session_id}, _from, state) do
    case TurnManager.whose_turn(session_id) do
      {:ok, agent_id} -> {:reply, {:ok, agent_id}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:pass_turn, session_id, current_agent, next_agent}, _from, state) do
    case TurnManager.verify_turn(session_id, current_agent) do
      {:ok, _} ->
        TurnManager.pass_turn(session_id, current_agent, next_agent)
        {:reply, :ok, state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:complete_session, session_id, result}, _from, state) do
    case lookup_session(session_id) do
      {:ok, session} ->
        completed_session = %{session | status: :completed, result: result}
        :ets.insert(@sessions_table, {session_id, completed_session})

        # Post completion to blackboard
        Blackboard.post_frame(%{
          id: "cooperation_session_complete_#{session_id}",
          type: :event,
          content: %{
            event: :session_completed,
            session_id: session_id,
            result: result
          },
          source: "mcp_cooperation"
        })

        {:reply, :ok, state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:list_sessions, _from, state) do
    sessions =
      @sessions_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, session} -> session end)
      |> Enum.filter(&(&1.status == :active))

    {:reply, sessions, state}
  end

  @impl true
  def terminate(_reason, _state) do
    safe_delete_table(@sessions_table)
    safe_delete_table(@envelopes_table)
    safe_delete_table(@turn_state_table)
    # TurnManager lazily creates this table - clean it up here
    safe_delete_table(:cooperation_turn_history)
    :ok
  end

  ## Private Functions

  defp ensure_table(name, opts) do
    case :ets.whereis(name) do
      :undefined -> :ets.new(name, opts)
      existing -> existing
    end
  end

  defp safe_delete_table(table) do
    if :ets.whereis(table) != :undefined, do: :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end

  defp lookup_session(session_id) do
    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] -> {:ok, session}
      [] -> {:error, :session_not_found}
    end
  end

  defp store_envelope(session_id, envelope) do
    :ets.insert(@envelopes_table, {session_id, envelope})
    :ok
  end

  defp update_envelope(session_id, envelope) do
    # Remove old version and insert updated
    @envelopes_table
    |> :ets.lookup(session_id)
    |> Enum.each(fn {sid, old_envelope} ->
      if old_envelope.id == envelope.id do
        :ets.delete_object(@envelopes_table, {sid, old_envelope})
      end
    end)

    :ets.insert(@envelopes_table, {session_id, envelope})
    :ok
  end

  defp broadcast_envelope(session_id, envelope) do
    # Broadcast via Phoenix.PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:cooperation:#{session_id}",
      {:envelope_sent, envelope}
    )

    # Also post to blackboard for audit trail
    Blackboard.post_frame(%{
      id: "cooperation_envelope_#{envelope.id}",
      type: :event,
      content: %{
        event: :envelope_sent,
        session_id: session_id,
        envelope_type: envelope.type,
        from: envelope.from,
        to: envelope.to,
        timestamp: envelope.timestamp
      },
      source: "mcp_cooperation"
    })

    :ok
  end
end
