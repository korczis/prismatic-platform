defmodule Prismatic.MCP.PubSub do
  @moduledoc """
  PubSub Bridge for MCP Gateway - Phase 3.

  Enables cross-instance event broadcasting using Phoenix.PubSub:
  - Topic-based event distribution
  - SSE streaming support for web clients
  - Automatic subscription management
  - Event filtering and routing

  ## Topics

  - `mcp:system` - System-wide events (instance registration, health)
  - `mcp:coordination` - Cross-instance coordination events
  - `mcp:tools` - Tool execution and results
  - `mcp:cache` - Cache invalidation events

  ## Event Structure

      %{
        type: :instance_registered | :health_check | :tool_executed | :cache_invalidated,
        source_instance: string(),
        timestamp: DateTime.t(),
        data: map()
      }
  """

  require Logger

  @pubsub_name Prismatic.PubSub
  @topics ["mcp:system", "mcp:coordination", "mcp:tools", "mcp:cache", "mcp:health"]

  # Client API

  @doc """
  Subscribe to a specific topic.

  ## Examples

      iex> Prismatic.MCP.PubSub.subscribe("mcp:system")
      :ok

      iex> Prismatic.MCP.PubSub.subscribe("mcp:tools", filter: fn event -> event.type == :tool_executed end)
      :ok
  """
  @spec subscribe(term(), term()) :: term()
  def subscribe(topic, opts \\ []) when topic in @topics do
    case Phoenix.PubSub.subscribe(@pubsub_name, topic) do
      :ok ->
        if filter_fn = Keyword.get(opts, :filter) do
          # Store filter in process dictionary for this topic
          Process.put({__MODULE__, :filter, topic}, filter_fn)
        end

        Logger.debug("Subscribed to topic: #{topic}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to subscribe to topic #{topic}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Unsubscribe from a specific topic.
  """
  @spec unsubscribe(term()) :: term()
  def unsubscribe(topic) when topic in @topics do
    Phoenix.PubSub.unsubscribe(@pubsub_name, topic)
    Process.delete({__MODULE__, :filter, topic})
    Logger.debug("Unsubscribed from topic: #{topic}")
    :ok
  end

  @doc """
  Broadcast an event to a specific topic.

  Events are automatically enriched with timestamp and source_instance
  if not provided.

  ## Examples

      iex> event = %{type: :test_event, data: %{message: "hello"}}
      iex> Prismatic.MCP.PubSub.broadcast("mcp:system", event)
      :ok
  """
  @spec broadcast(term(), term()) :: term()
  def broadcast(topic, event) when topic in @topics do
    event = ensure_event_structure(event)

    case Phoenix.PubSub.broadcast(@pubsub_name, topic, {:mcp_event, event}) do
      :ok ->
        :telemetry.execute(
          [:mcp, :pubsub, :broadcast],
          %{},
          %{topic: topic, event_type: event.type}
        )

        Logger.debug("Broadcast event to #{topic}: #{event.type}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to broadcast to #{topic}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Broadcast to multiple topics at once.

  Returns `{:ok, count}` where count is the number of successful broadcasts.

  ## Examples

      iex> event = %{type: :test_broadcast, data: %{message: "test"}}
      iex> {:ok, count} = Prismatic.MCP.PubSub.broadcast_multi(["mcp:system", "mcp:coordination"], event)
      iex> count
      2
  """
  @spec broadcast_multi(term(), term()) :: term()
  def broadcast_multi(topics, event) when is_list(topics) do
    results =
      Enum.map(topics, fn topic ->
        broadcast(topic, event)
      end)

    success_count = Enum.count(results, &(&1 == :ok))
    {:ok, success_count}
  end

  @doc """
  List all available topics.
  """
  def topics, do: @topics

  @doc """
  Get the PubSub adapter name.
  """
  def pubsub_name, do: @pubsub_name

  # Helper Functions

  defp ensure_event_structure(event) do
    event
    |> Map.put_new(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    |> Map.put_new(:source_instance, get_instance_id())
  end

  defp get_instance_id do
    # Try to get instance ID from application config or generate one
    case Application.get_env(:prismatic_mcp, :instance_id) do
      nil ->
        # Generate a temporary instance ID
        "mcp-gateway-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"

      id ->
        id
    end
  end

  # Topic-Specific Helpers

  @doc """
  Broadcast instance registration event.
  """
  @spec broadcast_instance_registered(term(), term()) :: term()
  def broadcast_instance_registered(instance_id, url) do
    broadcast("mcp:system", %{
      type: :instance_registered,
      data: %{
        instance_id: instance_id,
        url: url
      }
    })
  end

  @doc """
  Broadcast health check result to both mcp:system and mcp:health topics.
  """
  @spec broadcast_health_check(term(), term(), term()) :: term()
  def broadcast_health_check(instance_id, status, metadata \\ %{}) do
    event = %{
      type: :health_check,
      data: %{
        instance_id: instance_id,
        status: status,
        metadata: metadata
      }
    }

    # Broadcast to both topics for backward compatibility and dedicated health monitoring
    broadcast("mcp:system", event)
    broadcast("mcp:health", event)
  end

  @doc """
  Broadcast tool execution event.
  """
  @spec broadcast_tool_executed(term(), term(), term()) :: term()
  def broadcast_tool_executed(tool_name, result, metadata \\ %{}) do
    broadcast("mcp:tools", %{
      type: :tool_executed,
      data: %{
        tool_name: tool_name,
        result: result,
        metadata: metadata
      }
    })
  end

  @doc """
  Broadcast cache invalidation event.
  """
  @spec broadcast_cache_invalidated(term(), term()) :: term()
  def broadcast_cache_invalidated(instance_id, reason \\ :manual) do
    broadcast("mcp:cache", %{
      type: :cache_invalidated,
      data: %{
        instance_id: instance_id,
        reason: reason
      }
    })
  end

  @doc """
  Broadcast coordination event for cross-instance work distribution.
  """
  @spec broadcast_coordination(term(), term()) :: term()
  def broadcast_coordination(event_type, data) do
    broadcast("mcp:coordination", %{
      type: event_type,
      data: data
    })
  end
end
