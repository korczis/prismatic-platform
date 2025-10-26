defmodule PrismaticWeb.PubSub do
  @moduledoc """
  Phoenix PubSub wrapper for Prismatic Web application.

  Provides convenient functions for subscribing to and broadcasting events.
  """

  @doc """
  Subscribe to multiple topics.

  ## Examples

      PrismaticWeb.PubSub.subscribe(["observability_metrics", "observability_alerts"])
  """
  def subscribe(topics) when is_list(topics) do
    Enum.each(topics, &subscribe/1)
  end

  @doc """
  Subscribe to a topic.

  ## Examples

      PrismaticWeb.PubSub.subscribe("observability_metrics")
      PrismaticWeb.PubSub.subscribe("agents:coordination")
  """
  def subscribe(topic) when is_binary(topic) do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
  end

  @doc """
  Broadcast a message to a topic.

  ## Examples

      PrismaticWeb.PubSub.broadcast("observability_metrics", {:metric, %{cpu: 85}})
  """
  def broadcast(topic, message) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
  end

  @doc """
  Broadcast a message to a topic with a specific event.

  ## Examples

      PrismaticWeb.PubSub.broadcast("agents:coordination", "agent_status", %{agent_id: "test", status: :active})
  """
  def broadcast(topic, event, payload) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {event, payload})
  end

  @doc """
  Get the PubSub server name.
  """
  def server_name do
    Prismatic.PubSub
  end
end
