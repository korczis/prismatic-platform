defmodule PrismaticAgents.Protocol.Handler do
  @moduledoc """
  Protocol message handler behaviour and utilities.

  Provides a behaviour for implementing protocol message handlers
  and utilities for dispatching messages to appropriate handlers.

  ## Implementing a Handler

      defmodule MyAgent.ProtocolHandler do
        @behaviour PrismaticAgents.Protocol.Handler

        @impl true
        def handle_command(message, state) do
          case message.payload.action do
            :analyze ->
              result = perform_analysis(message.payload.params)
              {:reply, :ok, result, state}

            :stop ->
              {:stop, :normal, state}

            _ ->
              {:reply, :error, {:unknown_action, message.payload.action}, state}
          end
        end

        @impl true
        def handle_event(message, state) do
          Logger.info("Received event: \#{message.payload.event_type}")
          {:noreply, state}
        end
      end

  ## Handler Return Values

  - `{:reply, status, result, new_state}` - Send response and continue
  - `{:noreply, new_state}` - No response, continue
  - `{:stop, reason, new_state}` - Stop the handler process

  ## Dispatching Messages

      # Automatic dispatch based on message type
      Protocol.Handler.dispatch(message, handler_module, state)

  """

  alias PrismaticAgents.Protocol
  alias PrismaticAgents.Protocol.Message

  @type handler_result ::
          {:reply, Protocol.message_status(), term(), term()}
          | {:noreply, term()}
          | {:stop, term(), term()}

  @doc """
  Handle a command message.

  Called when a command message is received. Should process the command
  and return an appropriate response.

  ## Parameters

  - `message` - The command message
  - `state` - Current handler state

  ## Returns

  - `{:reply, status, result, new_state}` - Send response with status and result
  - `{:stop, reason, new_state}` - Stop processing

  """
  @callback handle_command(message :: Message.t(), state :: term()) :: handler_result()

  @doc """
  Handle an event message.

  Called when an event message is received. Events are typically
  fire-and-forget notifications.

  ## Parameters

  - `message` - The event message
  - `state` - Current handler state

  ## Returns

  - `{:noreply, new_state}` - Continue processing
  - `{:stop, reason, new_state}` - Stop processing

  """
  @callback handle_event(message :: Message.t(), state :: term()) :: handler_result()

  @doc """
  Handle a heartbeat message.

  Called when a heartbeat message is received. Typically used
  by monitoring systems to track agent health.

  ## Parameters

  - `message` - The heartbeat message
  - `state` - Current handler state

  ## Returns

  - `{:noreply, new_state}` - Continue processing
  - `{:reply, status, result, new_state}` - Send acknowledgment

  """
  @callback handle_heartbeat(message :: Message.t(), state :: term()) :: handler_result()

  @doc """
  Handle a response message.

  Called when a response message is received. Used when an agent
  is waiting for responses from other agents or services.

  ## Parameters

  - `message` - The response message
  - `state` - Current handler state

  ## Returns

  - `{:noreply, new_state}` - Continue processing
  - `{:stop, reason, new_state}` - Stop processing

  """
  @callback handle_response(message :: Message.t(), state :: term()) :: handler_result()

  # Optional callbacks with default implementations
  @optional_callbacks handle_heartbeat: 2, handle_response: 2

  @doc """
  Dispatches a message to the appropriate handler callback.

  ## Parameters

  - `message` - The protocol message to dispatch
  - `handler_module` - Module implementing the Handler behaviour
  - `state` - Current handler state

  ## Returns

  The result from the appropriate handler callback.

  ## Examples

      iex> cmd = Protocol.command("agent", :test, %{})
      iex> Handler.dispatch(cmd, MyHandler, %{})
      {:reply, :ok, %{result: "done"}, %{}}

  """
  @spec dispatch(Message.t(), module(), term()) :: handler_result()
  def dispatch(%Message{type: type} = message, handler_module, state) do
    case type do
      :command ->
        handler_module.handle_command(message, state)

      :event ->
        handler_module.handle_event(message, state)

      :heartbeat ->
        if function_exported?(handler_module, :handle_heartbeat, 2) do
          handler_module.handle_heartbeat(message, state)
        else
          default_handle_heartbeat(message, state)
        end

      :response ->
        if function_exported?(handler_module, :handle_response, 2) do
          handler_module.handle_response(message, state)
        else
          default_handle_response(message, state)
        end
    end
  end

  @doc """
  Dispatches a decoded binary message.

  Decodes the binary and dispatches to the appropriate handler.

  ## Parameters

  - `binary` - JSON encoded message
  - `handler_module` - Module implementing the Handler behaviour
  - `state` - Current handler state

  ## Returns

  - `{:ok, result}` - Successfully dispatched and handled
  - `{:error, reason}` - Decode or dispatch failed

  """
  @spec dispatch_binary(binary(), module(), term()) :: {:ok, handler_result()} | {:error, term()}
  def dispatch_binary(binary, handler_module, state) when is_binary(binary) do
    case Protocol.decode(binary) do
      {:ok, message} ->
        result = dispatch(message, handler_module, state)
        {:ok, result}

      {:error, reason} ->
        {:error, {:decode_failed, reason}}
    end
  end

  @doc """
  Creates a response message from a handler result.

  Converts handler return values to protocol response messages.

  ## Parameters

  - `original_message` - The original command message being responded to
  - `handler_result` - The result from a handler callback

  ## Returns

  - `{:ok, response_message}` - Response message created
  - `{:ok, nil}` - No response needed (noreply or stop)

  ## Examples

      iex> cmd = Protocol.command("agent", :test, %{})
      iex> result = {:reply, :ok, %{data: "done"}, %{}}
      iex> {:ok, resp} = Handler.create_response(cmd, result)
      iex> resp.correlation_id == cmd.id
      true

  """
  @spec create_response(Message.t(), handler_result()) ::
          {:ok, Message.t() | nil} | {:error, term()}
  def create_response(%Message{id: cmd_id}, {:reply, status, result, _state}) do
    response = Protocol.response(cmd_id, status, result)
    {:ok, response}
  end

  def create_response(_message, {:noreply, _state}) do
    {:ok, nil}
  end

  def create_response(_message, {:stop, _reason, _state}) do
    {:ok, nil}
  end

  def create_response(_message, invalid_result) do
    {:error, {:invalid_handler_result, invalid_result}}
  end

  @doc """
  Wraps a handler module to provide GenServer-compatible message handling.

  Returns a function that can be used in GenServer handle_call/handle_info
  to process protocol messages.

  ## Usage in GenServer

      def handle_call({:protocol_message, binary}, _from, state) do
        handler_fn = Protocol.Handler.wrap(MyHandler)
        {response, new_state} = handler_fn.(binary, state)
        {:reply, response, new_state}
      end

  """
  @spec wrap(module()) :: (binary(), term() -> {term(), term()})
  def wrap(handler_module) do
    fn binary, state ->
      case dispatch_binary(binary, handler_module, state) do
        {:ok, {:reply, status, result, new_state}} ->
          {{status, result}, new_state}

        {:ok, {:noreply, new_state}} ->
          {:ok, new_state}

        {:ok, {:stop, reason, new_state}} ->
          {{:stop, reason}, new_state}

        {:error, reason} ->
          {{:error, reason}, state}
      end
    end
  end

  # Default handler implementations

  defp default_handle_heartbeat(_message, state) do
    {:noreply, state}
  end

  defp default_handle_response(_message, state) do
    {:noreply, state}
  end

  # Utility for building simple handlers

  @doc """
  Creates a simple command handler from a function map.

  This is a convenience for creating handlers without defining a full module.

  ## Parameters

  - `handlers` - Map of action atoms to handler functions

  ## Examples

      handlers = %{
        analyze: fn params, state -> {:ok, do_analysis(params), state} end,
        validate: fn params, state -> {:ok, do_validation(params), state} end
      }

      handler_fn = Protocol.Handler.simple_command_handler(handlers)
      # Use in message processing...

  """
  @spec simple_command_handler(%{atom() => (map(), term() -> {atom(), term(), term()})}) ::
          (Message.t(), term() -> handler_result())
  def simple_command_handler(handlers) when is_map(handlers) do
    fn %Message{payload: %{action: action, params: params}}, state ->
      case Map.get(handlers, action) do
        nil ->
          {:reply, :error, {:unknown_action, action}, state}

        handler_fn when is_function(handler_fn, 2) ->
          case handler_fn.(params, state) do
            {:ok, result, new_state} ->
              {:reply, :ok, result, new_state}

            {:error, reason, new_state} ->
              {:reply, :error, reason, new_state}

            other ->
              {:reply, :error, {:invalid_handler_return, other}, state}
          end
      end
    end
  end
end
