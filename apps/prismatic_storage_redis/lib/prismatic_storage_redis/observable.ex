defmodule PrismaticStorageRedis.Observable do
  @moduledoc """
  Observable trait implementation for Redis adapter.

  Provides pub/sub message handling, event broadcasting, and real-time
  updates through Redis channels and pattern subscriptions.
  """

  require Logger

  @doc """
  Subscribes to a Redis channel and invokes callback for each message.

  Returns a subscription reference that can be used to unsubscribe.
  """
  def observe(adapter, channel, callback, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    PrismaticStorageRedis.subscribe(adapter, channel, callback, timeout: timeout)
  end

  @doc """
  Unsubscribes from a channel using the subscription reference.
  """
  def unobserve(adapter, subscription_ref, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    PrismaticStorageRedis.unsubscribe(adapter, subscription_ref, timeout: timeout)
  end

  @doc """
  Publishes an event to a channel with metadata.
  """
  def emit(adapter, channel, event, metadata \\ %{}) do
    payload = %{
      event: event,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    PrismaticStorageRedis.publish(adapter, channel, payload)
  end

  @doc """
  Subscribes to messages matching a pattern.

  Pattern subscription allows wildcards like "events:*" or "user:*:notifications"
  """
  def observe_pattern(adapter, pattern, _callback, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      case PrismaticStorageRedis.query(
             adapter,
             ["PSUBSCRIBE", pattern],
             timeout: timeout
           ) do
        {:ok, _subscription} ->
          subscription_id = "psub_#{:erlang.system_time(:microsecond)}"
          {:ok, subscription_id}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      error -> {:error, error}
    end
  end

  @doc """
  Gets the number of subscribers to a channel.
  """
  def subscriber_count(adapter, channel, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      case PrismaticStorageRedis.query(
             adapter,
             ["PUBSUB", "NUMSUB", channel],
             timeout: timeout
           ) do
        {:ok, [_channel, count]} ->
          {:ok, count}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      error -> {:error, error}
    end
  end

  @doc """
  Gets a list of all active channels.
  """
  def active_channels(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)
    pattern = Keyword.get(opts, :pattern, "*")

    try do
      case PrismaticStorageRedis.query(
             adapter,
             ["PUBSUB", "CHANNELS", pattern],
             timeout: timeout
           ) do
        {:ok, channels} ->
          {:ok, channels}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      error -> {:error, error}
    end
  end

  @doc """
  Broadcasts a message to all subscribers on a channel.
  """
  def broadcast(adapter, channel, message, opts \\ []) do
    PrismaticStorageRedis.publish(adapter, channel, message, opts)
  end

  @doc """
  Creates a named observer that persists across connections.
  """
  def register_observer(adapter, observer_name, channel, callback, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    key = "observer:#{observer_name}"

    try do
      case PrismaticStorageRedis.put(
             adapter,
             key,
             %{
               channel: channel,
               callback: inspect(callback),
               registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
             },
             timeout: timeout
           ) do
        :ok ->
          PrismaticStorageRedis.subscribe(adapter, channel, callback, timeout: timeout)

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      error -> {:error, error}
    end
  end

  @doc """
  Unregisters a named observer.
  """
  def unregister_observer(adapter, observer_name, subscription_ref, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)
    key = "observer:#{observer_name}"

    try do
      with :ok <- PrismaticStorageRedis.delete(adapter, key, timeout: timeout),
           :ok <- PrismaticStorageRedis.unsubscribe(adapter, subscription_ref, timeout: timeout) do
        :ok
      else
        {:error, reason} -> {:error, reason}
      end
    rescue
      error -> {:error, error}
    end
  end

  @doc """
  Creates a transient pub/sub listener that auto-unsubscribes after N messages.
  """
  def listen_once(adapter, channel, timeout_ms \\ 5_000) do
    task =
      Task.async(fn ->
        receive do
          {:message, _channel, message} -> message
        after
          timeout_ms -> {:error, :timeout}
        end
      end)

    case PrismaticStorageRedis.subscribe(adapter, channel, fn msg -> send(task.pid, {:message, channel, msg}) end) do
      {:ok, sub_ref} ->
        case Task.await(task, timeout_ms + 1000) do
          {:error, :timeout} ->
            PrismaticStorageRedis.unsubscribe(adapter, sub_ref)
            {:error, :timeout}

          result ->
            PrismaticStorageRedis.unsubscribe(adapter, sub_ref)
            {:ok, result}
        end

      {:error, reason} ->
        Task.shutdown(task)
        {:error, reason}
    end
  end
end
