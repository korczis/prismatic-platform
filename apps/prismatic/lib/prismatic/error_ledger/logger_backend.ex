defmodule Prismatic.ErrorLedger.LoggerBackend do
  @moduledoc """
  OTP-compliant Logger backend for the Prismatic Unified Error Ledger.

  Implements `:gen_event` behaviour for seamless integration with Elixir Logger.
  Writes structured error events to JSONL files and integrates with platform services.

  ## Features

  - **Non-Blocking**: All operations complete in <1ms
  - **Daily JSONL Rotation**: Automatic date-based file rotation
  - **Blackboard Integration**: Posts error frames for real-time coordination
  - **KnowledgeSaver Integration**: Records session-aware errors for replay
  - **PubSub Broadcasting**: Enables LiveView real-time updates
  - **Configurable Levels**: Filter which log levels to capture

  ## Configuration

      config :logger, :backends, [
        :console,
        Prismatic.ErrorLedger.LoggerBackend
      ]

      config :logger, Prismatic.ErrorLedger.LoggerBackend,
        level: :warning,
        metadata: :all

  ## Integration Flow

  1. Logger event received via `handle_event/2`
  2. Event filtered by level (default: `:warning` and above)
  3. Event converted to `%Prismatic.ErrorLedger.Event{}`
  4. Event written to JSONL file (non-blocking buffered I/O)
  5. Fire-and-forget async tasks for integrations:
     - Blackboard: `post_frame/1`
     - KnowledgeSaver: `record_event/3` (if session_id present)
     - PubSub: `broadcast/3` to "errors" topic

  ## OTP Compliance

  This module implements the `:gen_event` behaviour required by Logger.
  All callbacks must complete quickly to avoid blocking the Logger process.
  Heavy operations are delegated to async tasks.

  ## Telemetry Events

  - `[:prismatic, :error_ledger, :event, :logged]` - Event logged
  - `[:prismatic, :error_ledger, :integration, :blackboard]` - Blackboard post
  - `[:prismatic, :error_ledger, :integration, :knowledge_saver]` - KnowledgeSaver record
  - `[:prismatic, :error_ledger, :integration, :pubsub]` - PubSub broadcast
  """

  @behaviour :gen_event

  require Logger

  alias Prismatic.ErrorLedger.{Event, Writer}

  @type state :: %{
          level: Logger.level(),
          metadata: :all | [atom()],
          writer_state: Writer.state(),
          enabled: boolean(),
          integrations: %{
            blackboard: boolean(),
            knowledge_saver: boolean(),
            pubsub: boolean()
          }
        }

  # Default configuration
  @default_level :warning
  @default_metadata :all

  # Levels to capture (warning and above by default)
  @loggable_levels [:warning, :error]

  ## :gen_event Callbacks

  @doc false
  @impl :gen_event
  def init(__MODULE__) do
    init({__MODULE__, []})
  end

  @impl :gen_event
  def init({__MODULE__, opts}) when is_list(opts) do
    config = configure(opts)

    case Writer.init() do
      {:ok, writer_state} ->
        state = %{
          level: config.level,
          metadata: config.metadata,
          writer_state: writer_state,
          enabled: config.enabled,
          integrations: %{
            blackboard: config.blackboard_enabled,
            knowledge_saver: config.knowledge_saver_enabled,
            pubsub: config.pubsub_enabled
          }
        }

        {:ok, state}

      {:error, reason} ->
        {:error, {:writer_init_failed, reason}}
    end
  end

  @doc false
  @impl :gen_event
  def handle_call({:configure, opts}, state) do
    config = configure(opts)

    new_state = %{
      state
      | level: config.level,
        metadata: config.metadata,
        enabled: config.enabled,
        integrations: %{
          blackboard: config.blackboard_enabled,
          knowledge_saver: config.knowledge_saver_enabled,
          pubsub: config.pubsub_enabled
        }
    }

    {:ok, :ok, new_state}
  end

  @impl true
  def handle_call(:state, state) do
    {:ok, state, state}
  end

  @doc false
  @impl :gen_event
  def handle_event({level, gl, {Logger, message, timestamp, metadata}}, state) do
    if should_log?(level, state) && node(gl) == node() do
      handle_log_event(level, message, timestamp, metadata, state)
    else
      {:ok, state}
    end
  end

  def handle_event(:flush, state) do
    case Writer.sync(state.writer_state) do
      :ok -> {:ok, state}
      {:error, _reason} -> {:ok, state}
    end
  end

  def handle_event(_, state) do
    {:ok, state}
  end

  @doc false
  @impl :gen_event
  def handle_info(_msg, state) do
    {:ok, state}
  end

  @doc false
  @impl :gen_event
  def terminate(_reason, state) do
    Writer.close(state.writer_state)
    :ok
  end

  @doc false
  @impl :gen_event
  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  ## Private Functions

  defp configure(opts) do
    env_config = Application.get_env(:logger, __MODULE__, [])
    app_config = Application.get_env(:prismatic, :error_ledger, [])

    merged = Keyword.merge(env_config, opts)

    %{
      level: Keyword.get(merged, :level, @default_level),
      metadata: Keyword.get(merged, :metadata, @default_metadata),
      enabled: Keyword.get(app_config, :enabled, true),
      blackboard_enabled: Keyword.get(app_config, :blackboard_enabled, true),
      knowledge_saver_enabled: Keyword.get(app_config, :knowledge_saver_enabled, true),
      pubsub_enabled: Keyword.get(app_config, :pubsub_enabled, true)
    }
  end

  defp should_log?(_level, %{enabled: false}), do: false

  defp should_log?(level, %{level: config_level}) do
    level in @loggable_levels && Logger.compare_levels(level, config_level) != :lt
  end

  defp handle_log_event(level, message, timestamp, metadata, state) do
    # Create structured event
    event = Event.new(level, message, timestamp, metadata)

    # Write to JSONL file (primary storage)
    state = write_to_file(event, state)

    # Fire-and-forget async integrations
    async_integrations(event, state.integrations)

    # Emit telemetry
    emit_telemetry(event)

    {:ok, state}
  end

  defp write_to_file(event, state) do
    case Writer.write_event(state.writer_state, event) do
      {:ok, new_writer_state} ->
        %{state | writer_state: new_writer_state}

      {:error, reason} ->
        # Log to stderr but don't recurse through Logger
        :io.format(:standard_error, "[ErrorLedger] Write failed: ~p~n", [reason])
        state
    end
  end

  defp async_integrations(event, integrations) do
    event_map = Event.to_map(event)

    # Blackboard integration - fire and forget
    if integrations.blackboard do
      Task.start(fn -> post_to_blackboard(event_map) end)
    end

    # KnowledgeSaver integration - only if session_id present
    if integrations.knowledge_saver && event.session_id do
      Task.start(fn -> record_to_knowledge_saver(event.session_id, event_map) end)
    end

    # PubSub broadcast for LiveView
    if integrations.pubsub do
      Task.start(fn -> broadcast_to_pubsub(event_map) end)
    end

    :ok
  end

  defp post_to_blackboard(event_map) do
    frame = %{
      type: :error,
      payload: event_map,
      timestamp: event_map.ts,
      source: "error_ledger"
    }

    # Use the production Blackboard with runtime module check
    try do
      blackboard_module = Module.concat([PrismaticBlackboard])

      if Code.ensure_loaded?(blackboard_module) do
        case apply(blackboard_module, :start_link, [[name: :error_ledger_blackboard]]) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          {:error, _reason} -> :ok
        end

        apply(blackboard_module, :put, [:error_ledger_blackboard, frame])

        :telemetry.execute(
          [:prismatic, :error_ledger, :integration, :blackboard],
          %{count: 1},
          %{event_id: event_map.id}
        )
      end
    rescue
      e ->
        :io.format(:standard_error, "[ErrorLedger] Blackboard post failed: ~p~n", [e])
    end

    :ok
  end

  defp record_to_knowledge_saver(session_id, event_map) do
    try do
      Prismatic.KnowledgeSaver.record_event(session_id, :error, event_map)

      :telemetry.execute(
        [:prismatic, :error_ledger, :integration, :knowledge_saver],
        %{count: 1},
        %{session_id: session_id, event_id: event_map.id}
      )
    rescue
      e ->
        :io.format(:standard_error, "[ErrorLedger] KnowledgeSaver record failed: ~p~n", [e])
    end

    :ok
  end

  defp broadcast_to_pubsub(event_map) do
    try do
      # Publish a DOMAIN message on the shared PubSub, not through the web endpoint.
      #
      # This used to be `Module.concat([PrismaticWeb, Endpoint])` + `apply(:broadcast, ...)`,
      # i.e. a domain app reaching into the web layer by runtime reflection. Because
      # `Phoenix.Endpoint.broadcast/3` wraps the payload in a `%Phoenix.Socket.Broadcast{}`,
      # every consumer — including consumers in domain apps — was forced to pattern-match a
      # *web* struct, which is what made :prismatic and :prismatic_telemetry depend on the
      # :phoenix package. They only got away with it because the retired :sparkline app
      # happened to supply :phoenix transitively.
      #
      # A plain tuple over Phoenix.PubSub keeps the contract in the domain. Subscribers via
      # `Phoenix.PubSub.subscribe/2` and via `PrismaticWeb.Endpoint.subscribe/1` both receive
      # it, since the endpoint's pubsub_server IS Prismatic.PubSub.
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "errors", {:new_error, event_map})

      :telemetry.execute(
        [:prismatic, :error_ledger, :integration, :pubsub],
        %{count: 1},
        %{event_id: event_map.id}
      )
    rescue
      e ->
        :io.format(:standard_error, "[ErrorLedger] PubSub broadcast failed: ~p~n", [e])
    end

    :ok
  end

  defp emit_telemetry(event) do
    :telemetry.execute(
      [:prismatic, :error_ledger, :event, :logged],
      %{count: 1},
      %{
        level: event.level,
        component: event.component,
        session_id: event.session_id
      }
    )
  end
end
