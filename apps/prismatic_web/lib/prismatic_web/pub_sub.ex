defmodule Prismatic.PubSub do
  @moduledoc """
  Phoenix PubSub wrapper for Prismatic Web application.

  Provides convenient functions for subscribing to and broadcasting events.
  """

  @doc """
  Subscribe to a topic or multiple topics.

  ## Examples

      Prismatic.PubSub.subscribe("observability_metrics")
      Prismatic.PubSub.subscribe(["observability_metrics", "observability_alerts"])
  """
  @spec subscribe(term()) :: term()
  def subscribe(topics) when is_list(topics) do
    Enum.each(topics, &subscribe/1)
  end

  @spec subscribe(term()) :: term()
  def subscribe(topic) when is_binary(topic) do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
  end

  @doc """
  Broadcast a message to a topic.

  ## Examples

      Prismatic.PubSub.broadcast("observability_metrics", {:metric, %{cpu: 85}})
  """
  @spec broadcast(term(), term()) :: term()
  def broadcast(topic, message) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
  end

  @doc """
  Broadcast a message to a topic with a specific event.

  ## Examples

      Prismatic.PubSub.broadcast("agents:coordination", "agent_status", %{agent_id: "test", status: :active})
  """
  @spec broadcast(term(), term(), term()) :: term()
  def broadcast(topic, event, payload) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {event, payload})
  end

  @doc """
  Get the PubSub server name.
  """
  @spec server_name() :: term()
  def server_name do
    Prismatic.PubSub
  end
end
