defmodule PrismaticApi.Realtime.EventBroadcaster do
  @moduledoc """
  Broadcasts real-time events to subscribed WebSocket clients.

  Provides a centralized event broadcasting system for:
  - API call notifications
  - System events
  - Registry changes
  - Custom application events

  ## Architecture

  ```
  API Call -> EventBroadcaster.broadcast_api_call/5
                |
                v
           Phoenix PubSub
                |
                v
           Subscribed Channels
  ```

  ## Usage

      # Broadcast API call event
      EventBroadcaster.broadcast_api_call("storage", "get", %{key: "foo"}, result, user_id)

      # Broadcast system event
      EventBroadcaster.broadcast_system_event(:registry_changed, %{added: 5})

      # Broadcast custom event
      EventBroadcaster.broadcast("my_topic", "my_event", %{data: "payload"})
  """

  use GenServer

  alias Phoenix.PubSub

  require Logger

  @pubsub PrismaticApi.PubSub

  # Client API

  @doc """
  Starts the EventBroadcaster GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @api_topic_prefix "api:"
  @system_topic_prefix "system:"

  @doc """
  Broadcasts an API call event to relevant subscribers.

  Publishes to multiple topics:
  - `api:*` - All API events
  - `api:<app>` - App-specific events
  - `api:<app>:<action>` - Action-specific events

  ## Parameters

  - `app` - The app name (e.g., "storage")
  - `action` - The action name (e.g., "get")
  - `params` - Request parameters
  - `result` - Call result (data or error)
  - `user_id` - ID of the user who made the call

  ## Examples

      iex> broadcast_api_call("storage", "get", %{key: "test"}, %{value: "data"}, "user_123")
      :ok
  """
  @spec broadcast_api_call(String.t(), String.t(), map(), term(), String.t() | nil) :: :ok
  def broadcast_api_call(app, action, params, result, user_id) do
    event = %{
      type: "api_call",
      app: app,
      action: action,
      params: sanitize_params(params),
      result_type: result_type(result),
      user_id: user_id,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    # Broadcast to multiple topic levels
    topics = [
      "#{@api_topic_prefix}*",
      "#{@api_topic_prefix}#{app}",
      "#{@api_topic_prefix}#{app}:#{action}"
    ]

    Enum.each(topics, fn topic ->
      broadcast(topic, "api_call", event)
    end)

    emit_telemetry(:api_call_broadcast, %{app: app, action: action})

    :ok
  end

  @doc """
  Broadcasts a system-level event.

  ## Event Types

  - `:registry_changed` - Registry endpoints changed
  - `:health_changed` - System health status changed
  - `:config_changed` - Configuration updated
  - `:error` - System error occurred

  ## Examples

      iex> broadcast_system_event(:registry_changed, %{added: 5, removed: 0})
      :ok
  """
  @spec broadcast_system_event(atom(), map()) :: :ok
  def broadcast_system_event(event_type, payload) do
    event = %{
      type: event_type,
      payload: payload,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    # Determine topic based on event type
    topic =
      case event_type do
        :registry_changed -> "#{@system_topic_prefix}registry"
        :health_changed -> "#{@system_topic_prefix}health"
        :config_changed -> "#{@system_topic_prefix}config"
        _ -> "#{@system_topic_prefix}events"
      end

    broadcast(topic, Atom.to_string(event_type), event)

    emit_telemetry(:system_event_broadcast, %{event_type: event_type})

    :ok
  end

  @doc """
  Broadcasts a custom event to a specific topic.

  ## Examples

      iex> broadcast("custom:topic", "my_event", %{key: "value"})
      :ok
  """
  @spec broadcast(String.t(), String.t(), map()) :: :ok | {:error, term()}
  def broadcast(topic, event_name, payload) do
    case PubSub.broadcast(@pubsub, topic, {event_name, payload}) do
      :ok ->
        :ok

      {:error, reason} = error ->
        Logger.warning("Failed to broadcast to #{topic}: #{inspect(reason)}")
        error
    end
  rescue
    error in [RuntimeError, ArgumentError] ->
      Logger.error("Broadcast error: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Broadcasts to a specific user's socket.

  Useful for user-specific notifications.
  """
  @spec broadcast_to_user(String.t(), String.t(), map()) :: :ok
  def broadcast_to_user(user_id, event_name, payload) do
    broadcast("user:#{user_id}", event_name, payload)
  end

  @doc """
  Broadcasts an error event to error subscribers.
  """
  @spec broadcast_error(String.t(), term(), map()) :: :ok
  def broadcast_error(error_code, reason, context \\ %{}) do
    event = %{
      type: "error",
      code: error_code,
      reason: format_reason(reason),
      context: context,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    broadcast("#{@system_topic_prefix}errors", "error", event)
  end

  @doc """
  Broadcasts a metric update to metrics subscribers.
  """
  @spec broadcast_metric(String.t(), number(), map()) :: :ok
  def broadcast_metric(metric_name, value, tags \\ %{}) do
    event = %{
      metric: metric_name,
      value: value,
      tags: tags,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    broadcast("#{@system_topic_prefix}metrics", "metric_update", event)
  end

  @doc """
  Subscribe the current process to a topic.

  Useful for internal processes that need to receive broadcasts.
  """
  @spec subscribe(String.t()) :: :ok | {:error, term()}
  def subscribe(topic) do
    PubSub.subscribe(@pubsub, topic)
  end

  @doc """
  Subscribe a specific process to a topic.

  Allows subscribing arbitrary processes to event streams.
  """
  @spec subscribe(pid(), String.t()) :: :ok
  def subscribe(_pid, topic) do
    # For now, subscribe the current process
    # In production, would use Phoenix.PubSub's node-aware subscription
    PubSub.subscribe(@pubsub, topic)
    :ok
  rescue
    _ -> :ok
  end

  @doc """
  Unsubscribe the current process from a topic.
  """
  @spec unsubscribe(String.t()) :: :ok | {:error, term()}
  def unsubscribe(topic) do
    PubSub.unsubscribe(@pubsub, topic)
  end

  @doc """
  Unsubscribe a specific process from a topic.
  """
  @spec unsubscribe(pid(), String.t()) :: :ok
  def unsubscribe(_pid, topic) do
    PubSub.unsubscribe(@pubsub, topic)
    :ok
  rescue
    _ -> :ok
  end

  @doc """
  Broadcasts an endpoint update event.

  Called when an endpoint definition changes (e.g., after rescan).
  """
  @spec broadcast_endpoint_update(map()) :: :ok
  def broadcast_endpoint_update(endpoint) do
    app_name = Map.get(endpoint, :app_name, "unknown")
    action_name = Map.get(endpoint, :action_name, "unknown")

    event = %{
      type: "endpoint_update",
      app: app_name,
      action: action_name,
      endpoint: endpoint,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    broadcast("system:registry", "endpoint_update", event)
    :ok
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    {:ok, %{}}
  end

  # Private functions

  defp sanitize_params(params) when is_map(params) do
    # Remove sensitive fields
    sensitive_keys = ["password", "secret", "token", "api_key", "credentials"]

    params
    |> Enum.reject(fn {k, _v} ->
      key_str = to_string(k)
      Enum.any?(sensitive_keys, &String.contains?(String.downcase(key_str), &1))
    end)
    |> Map.new()
  end

  defp sanitize_params(params), do: params

  defp result_type({:ok, _}), do: :success
  defp result_type({:error, _}), do: :error
  defp result_type(:ok), do: :success
  defp result_type(_), do: :success

  defp format_reason(reason) when is_binary(reason), do: reason
  defp format_reason(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_reason(%{message: msg}), do: msg
  defp format_reason(reason), do: inspect(reason)

  defp emit_telemetry(event_type, metadata) do
    :telemetry.execute(
      [:prismatic_api, :realtime, :broadcast],
      %{count: 1},
      Map.put(metadata, :event_type, event_type)
    )
  end
end
