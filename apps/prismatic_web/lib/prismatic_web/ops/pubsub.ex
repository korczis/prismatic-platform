defmodule PrismaticWeb.Ops.PubSub do
  @moduledoc """
  PubSub integration for the Ops Suite real-time features.

  Provides real-time updates for operation status changes, playbook execution progress,
  metrics collection, audit trail events, and system-wide operation notifications.
  """

  alias Phoenix.PubSub

  @pubsub_name PrismaticWeb.PubSub

  @doc """
  Broadcasts operation creation event.
  """
  @spec broadcast_operation_created(map()) :: :ok
  def broadcast_operation_created(operation) do
    PubSub.broadcast(@pubsub_name, "ops:operations", {:operation_created, operation})
    PubSub.broadcast(@pubsub_name, "ops:operation:#{operation.id}", {:operation_created, operation})
  end

  @doc """
  Broadcasts operation update event.
  """
  @spec broadcast_operation_updated(map()) :: :ok
  def broadcast_operation_updated(operation) do
    PubSub.broadcast(@pubsub_name, "ops:operations", {:operation_updated, operation})
    PubSub.broadcast(@pubsub_name, "ops:operation:#{operation.id}", {:operation_updated, operation})
  end

  @doc """
  Broadcasts operation deletion event.
  """
  @spec broadcast_operation_deleted(String.t()) :: :ok
  def broadcast_operation_deleted(operation_id) do
    PubSub.broadcast(@pubsub_name, "ops:operations", {:operation_deleted, operation_id})
    PubSub.broadcast(@pubsub_name, "ops:operation:#{operation_id}", {:operation_deleted, operation_id})
  end

  @doc """
  Broadcasts metric recorded event.
  """
  @spec broadcast_metric_recorded(map()) :: :ok
  def broadcast_metric_recorded(metric) do
    PubSub.broadcast(@pubsub_name, "ops:metrics", {:metric_recorded, metric})

    if metric.operation_id do
      PubSub.broadcast(@pubsub_name, "ops:operation:#{metric.operation_id}", {:metric_recorded, metric})
    end
  end

  @doc """
  Broadcasts execution created event.
  """
  @spec broadcast_execution_created(map()) :: :ok
  def broadcast_execution_created(execution) do
    PubSub.broadcast(@pubsub_name, "ops:executions", {:execution_created, execution})

    if execution.operation_id do
      PubSub.broadcast(@pubsub_name, "ops:operation:#{execution.operation_id}", {:execution_created, execution})
    end
  end

  @doc """
  Broadcasts execution updated event.
  """
  @spec broadcast_execution_updated(map()) :: :ok
  def broadcast_execution_updated(execution) do
    PubSub.broadcast(@pubsub_name, "ops:executions", {:execution_updated, execution})

    if execution.operation_id do
      PubSub.broadcast(@pubsub_name, "ops:operation:#{execution.operation_id}", {:execution_updated, execution})
    end
  end

  @doc """
  Subscribes to all operations events.
  """
  @spec subscribe_operations() :: :ok
  def subscribe_operations do
    PubSub.subscribe(@pubsub_name, "ops:operations")
  end

  @doc """
  Subscribes to all execution events.
  """
  @spec subscribe_executions() :: :ok
  def subscribe_executions do
    PubSub.subscribe(@pubsub_name, "ops:executions")
  end

  @doc """
  Subscribes to all metrics events.
  """
  @spec subscribe_metrics() :: :ok
  def subscribe_metrics do
    PubSub.subscribe(@pubsub_name, "ops:metrics")
  end

  @doc """
  Subscribes to specific operation events.
  """
  @spec subscribe_operation(String.t()) :: :ok
  def subscribe_operation(operation_id) do
    PubSub.subscribe(@pubsub_name, "ops:operation:#{operation_id}")
  end
end
