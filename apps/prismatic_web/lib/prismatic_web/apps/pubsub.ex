defmodule PrismaticWeb.Apps.PubSub do
  @moduledoc """
  PubSub integration for the Apps Registry real-time features.

  Provides real-time updates for application registration, health status changes,
  metrics updates, deployment events, and system-wide app notifications.
  """

  alias Phoenix.PubSub

  @pubsub_name PrismaticWeb.PubSub

  # App Registration Events

  @doc """
  Broadcasts app registration event.
  """
  @spec broadcast_app_registered(map()) :: :ok
  def broadcast_app_registered(app) do
    PubSub.broadcast(@pubsub_name, "apps:registry", {:app_registered, app})
    PubSub.broadcast(@pubsub_name, "apps:app:#{app.id}", {:app_registered, app})
  end

  @doc """
  Broadcasts app update event.
  """
  @spec broadcast_app_updated(map()) :: :ok
  def broadcast_app_updated(app) do
    PubSub.broadcast(@pubsub_name, "apps:registry", {:app_updated, app})
    PubSub.broadcast(@pubsub_name, "apps:app:#{app.id}", {:app_updated, app})
  end

  @doc """
  Broadcasts app deletion event.
  """
  @spec broadcast_app_deleted(String.t()) :: :ok
  def broadcast_app_deleted(app_id) do
    PubSub.broadcast(@pubsub_name, "apps:registry", {:app_deleted, app_id})
    PubSub.broadcast(@pubsub_name, "apps:app:#{app_id}", {:app_deleted, app_id})
  end

  # Health and Monitoring Events

  @doc """
  Broadcasts health status change event.
  """
  @spec broadcast_health_status_changed(map()) :: :ok
  def broadcast_health_status_changed(app) do
    PubSub.broadcast(@pubsub_name, "apps:health", {:health_status_changed, app})
    PubSub.broadcast(@pubsub_name, "apps:app:#{app.id}", {:health_status_changed, app})
  end

  @doc """
  Broadcasts metrics update event.
  """
  @spec broadcast_metrics_updated(map()) :: :ok
  def broadcast_metrics_updated(app) do
    PubSub.broadcast(@pubsub_name, "apps:metrics", {:metrics_updated, app})
    PubSub.broadcast(@pubsub_name, "apps:app:#{app.id}", {:metrics_updated, app})
  end

  @doc """
  Broadcasts usage recorded event.
  """
  @spec broadcast_usage_recorded(map()) :: :ok
  def broadcast_usage_recorded(app) do
    PubSub.broadcast(@pubsub_name, "apps:metrics", {:usage_recorded, app})
    PubSub.broadcast(@pubsub_name, "apps:app:#{app.id}", {:usage_recorded, app})
  end

  # Subscription Functions

  @doc """
  Subscribes to all registry events.
  """
  @spec subscribe_registry() :: :ok
  def subscribe_registry do
    PubSub.subscribe(@pubsub_name, "apps:registry")
  end

  @doc """
  Subscribes to specific application events.
  """
  @spec subscribe_app(String.t()) :: :ok
  def subscribe_app(app_id) do
    PubSub.subscribe(@pubsub_name, "apps:app:#{app_id}")
  end

  @doc """
  Subscribes to health monitoring events.
  """
  @spec subscribe_health() :: :ok
  def subscribe_health do
    PubSub.subscribe(@pubsub_name, "apps:health")
  end

  @doc """
  Subscribes to metrics events.
  """
  @spec subscribe_metrics() :: :ok
  def subscribe_metrics do
    PubSub.subscribe(@pubsub_name, "apps:metrics")
  end
end
