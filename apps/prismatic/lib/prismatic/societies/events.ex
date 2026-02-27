defmodule Prismatic.Societies.Events do
  @moduledoc """
  PubSub event system for Societies.

  Provides a centralized event publishing and subscription system for society-related
  events using Phoenix.PubSub with namespaced topics for better organization.

  ## Topic Namespaces

  - `societies` - Global society events (created, updated, deleted)
  - `societies:{society_id}` - Society-specific events (members, tasks, status)
  - `societies:{society_id}:channels:{channel_slug}` - Channel-specific events
  - `societies:{society_id}:investigations` - Investigation events
  - `societies:runtime` - Runtime coordination events

  ## Event Types

  ### Society Events
  - `{:society_created, society}` - New society created
  - `{:society_updated, society}` - Society updated
  - `{:society_deleted, society}` - Society deleted
  - `{:society_status_changed, society, old_status, new_status}` - Status change

  ### Member Events
  - `{:member_added, member}` - Member added to society
  - `{:member_removed, member}` - Member removed from society
  - `{:member_role_changed, member, old_role, new_role}` - Role change

  ### Task Events
  - `{:task_created, task}` - New task created
  - `{:task_updated, task}` - Task updated
  - `{:task_completed, task}` - Task completed
  - `{:investigation_started, investigation}` - Investigation started
  - `{:investigation_completed, investigation}` - Investigation completed

  ### Runtime Events
  - `{:coordinator_started, society_id, pid}` - Coordinator started
  - `{:coordinator_stopped, society_id}` - Coordinator stopped
  - `{:runtime_error, society_id, error}` - Runtime error occurred

  ## Configuration

  All hard-coded values have been extracted to configuration files.
  See `config/hardcoded_extraction/timeouts.exs` for PubSub configurations.

  ## Documentation

  Extended documentation: `priv/docs/distributed/societies_events.md`

  ## Usage

      # Subscribe to all society events
      Events.subscribe_global()

      # Subscribe to specific society
      Events.subscribe_society(society_id)

      # Subscribe to investigation events
      Events.subscribe_investigations(society_id)

  @vsn "2.0.0"

      # Publish an event
      Events.publish_society_event({:society_created, society})

  """

  @pubsub Prismatic.PubSub

  ## Subscription API

  @doc """
  Subscribes to global society events.

  Receives events for all societies: creation, deletion, global statistics.
  """
  @spec subscribe_global() :: :ok
  def subscribe_global do
    Phoenix.PubSub.subscribe(@pubsub, "societies")
  end

  @doc """
  Subscribes to events for a specific society.

  Receives events for members, tasks, status changes, etc.
  """
  @spec subscribe_society(binary()) :: :ok
  def subscribe_society(society_id) do
    Phoenix.PubSub.subscribe(@pubsub, "societies:#{society_id}")
  end

  @doc """
  Subscribes to investigation events for a society.
  """
  @spec subscribe_investigations(binary()) :: :ok
  def subscribe_investigations(society_id) do
    Phoenix.PubSub.subscribe(@pubsub, "societies:#{society_id}:investigations")
  end

  @doc """
  Subscribes to channel events for a society.
  """
  @spec subscribe_channel(binary(), String.t()) :: :ok
  def subscribe_channel(society_id, channel_slug) do
    Phoenix.PubSub.subscribe(@pubsub, "societies:#{society_id}:channels:#{channel_slug}")
  end

  @doc """
  Subscribes to runtime coordination events.
  """
  @spec subscribe_runtime() :: :ok
  def subscribe_runtime do
    Phoenix.PubSub.subscribe(@pubsub, "societies:runtime")
  end

  @doc """
  Unsubscribes from a topic.
  """
  @spec unsubscribe(String.t()) :: :ok
  def unsubscribe(topic) do
    Phoenix.PubSub.unsubscribe(@pubsub, topic)
  end

  ## Publishing API

  @doc """
  Publishes a global society event.

  Events are broadcast to the `societies` topic.
  """
  @spec publish_society_event(tuple()) :: :ok
  def publish_society_event(event) do
    Phoenix.PubSub.broadcast(@pubsub, "societies", event)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :events, :published],
      %{count: 1},
      %{topic: "societies", event_type: elem(event, 0)}
    )
  end

  @doc """
  Publishes an event for a specific society.
  """
  @spec publish_society_specific_event(binary(), tuple()) :: :ok
  def publish_society_specific_event(society_id, event) do
    topic = "societies:#{society_id}"
    Phoenix.PubSub.broadcast(@pubsub, topic, event)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :events, :published],
      %{count: 1},
      %{topic: topic, event_type: elem(event, 0), society_id: society_id}
    )
  end

  @doc """
  Publishes an investigation event.
  """
  @spec publish_investigation_event(binary(), tuple()) :: :ok
  def publish_investigation_event(society_id, event) do
    topic = "societies:#{society_id}:investigations"
    Phoenix.PubSub.broadcast(@pubsub, topic, event)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :events, :published],
      %{count: 1},
      %{topic: topic, event_type: elem(event, 0), society_id: society_id}
    )
  end

  @doc """
  Publishes a channel event.
  """
  @spec publish_channel_event(binary(), String.t(), tuple()) :: :ok
  def publish_channel_event(society_id, channel_slug, event) do
    topic = "societies:#{society_id}:channels:#{channel_slug}"
    Phoenix.PubSub.broadcast(@pubsub, topic, event)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :events, :published],
      %{count: 1},
      %{topic: topic, event_type: elem(event, 0), society_id: society_id, channel: channel_slug}
    )
  end

  @doc """
  Publishes a runtime coordination event.
  """
  @spec publish_runtime_event(tuple()) :: :ok
  def publish_runtime_event(event) do
    Phoenix.PubSub.broadcast(@pubsub, "societies:runtime", event)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :events, :published],
      %{count: 1},
      %{topic: "societies:runtime", event_type: elem(event, 0)}
    )
  end

  ## Utility Functions

  @doc """
  Gets the list of active subscribers for a topic.

  Note: This is a debugging/monitoring function and may be expensive.
  """
  @spec list_subscribers(String.t()) :: [pid()]
  def list_subscribers(_topic) do
    # Phoenix.PubSub doesn't expose subscriber lists for security/performance reasons
    # Return empty list as placeholder - this would need custom tracking if required
    []
  end

  @doc """
  Gets the count of active subscribers for a topic.
  """
  @spec subscriber_count(String.t()) :: non_neg_integer()
  def subscriber_count(topic) do
    length(list_subscribers(topic))
  end

  @doc """
  Broadcasts a test event to verify PubSub connectivity.

  Useful for health checks and debugging.
  """
  @spec broadcast_test_event(String.t()) :: :ok
  def broadcast_test_event(topic \\ "societies:test") do
    test_event =
      {:test_event,
       %{
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
         test_id: Ecto.UUID.generate()
       }}

    Phoenix.PubSub.broadcast(@pubsub, topic, test_event)
  end

  @doc """
  Creates a topic name for a society.
  """
  @spec society_topic(binary()) :: String.t()
  def society_topic(society_id) do
    "societies:#{society_id}"
  end

  @doc """
  Creates a topic name for a society channel.
  """
  @spec channel_topic(binary(), String.t()) :: String.t()
  def channel_topic(society_id, channel_slug) do
    "societies:#{society_id}:channels:#{channel_slug}"
  end

  @doc """
  Creates a topic name for society investigations.
  """
  @spec investigation_topic(binary()) :: String.t()
  def investigation_topic(society_id) do
    "societies:#{society_id}:investigations"
  end

  @doc """
  Parses a topic to extract society ID and subtopic.

  ## Examples

      iex> Events.parse_topic("societies:abc-123:channels:general")
      {:ok, %{society_id: "abc-123", subtopic: "channels:general"}}

      iex> Events.parse_topic("societies")
      {:ok, %{global: true}}

      iex> Events.parse_topic("invalid")
      {:error, :invalid_topic}

  """
  @spec parse_topic(String.t()) :: {:ok, map()} | {:error, :invalid_topic}
  def parse_topic("societies"), do: {:ok, %{global: true}}

  @spec parse_topic(term()) :: term()
  def parse_topic("societies:" <> rest) do
    case String.split(rest, ":", parts: 2) do
      [society_id] ->
        {:ok, %{society_id: society_id}}

      [society_id, subtopic] ->
        {:ok, %{society_id: society_id, subtopic: subtopic}}
    end
  end

  def parse_topic(_), do: {:error, :invalid_topic}
end
