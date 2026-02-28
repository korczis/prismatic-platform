defmodule Prismatic.CrossDomain.WebBridge do
  @moduledoc """
  Bridge between web interface and unified workflows.

  Provides real-time integration with Phoenix PubSub for live workflow updates,
  LiveView event broadcasting, and dashboard coordination.

  ## Features

  - **Real-Time Broadcasting**: Phoenix PubSub integration for live updates
  - **Workflow Event Streaming**: Real-time workflow status to LiveView clients
  - **Dashboard Coordination**: Update web dashboards from workflow execution
  - **Subscription Management**: Client subscription to workflow topics

  ## Event Types

  - `:workflow_started` - Workflow execution begins
  - `:workflow_step_completed` - Individual step completes
  - `:workflow_completed` - Entire workflow finishes successfully
  - `:workflow_failed` - Workflow execution fails
  - `:workflow_progress` - Periodic progress updates

  ## Usage

      alias Prismatic.CrossDomain.WebBridge

      # Broadcast workflow start
      :ok = WebBridge.broadcast_workflow_event("workflow-123", :workflow_started, %{
        name: "osint-investigation",
        steps_count: 5
      })

      # Subscribe to workflow updates
      :ok = WebBridge.subscribe_to_workflow("workflow-123")

      # Update dashboard with metrics
      :ok = WebBridge.update_dashboard(:performance, %{
        latency_ms: 150,
        throughput: 1000
      })

  ## Integration with LiveView

      defmodule MyAppWeb.WorkflowLive do
        use MyAppWeb, :live_view

        alias Prismatic.CrossDomain.WebBridge

        @impl true
        def mount(%{"id" => workflow_id}, _session, socket) do
          if connected?(socket) do
            WebBridge.subscribe_to_workflow(workflow_id)
          end

          {:ok, assign(socket, workflow_id: workflow_id)}
        end

        @impl true
        def handle_info({:workflow_event, event_type, data}, socket) do
          {:noreply, update_workflow_display(socket, event_type, data)}
        end
      end

  """

  require Logger

  alias Prismatic.CrossDomain.Workflow.Step

  @pubsub_name Prismatic.PubSub

  @type event_type ::
          :workflow_started
          | :workflow_step_completed
          | :workflow_completed
          | :workflow_failed
          | :workflow_progress
          | :workflow_cancelled

  @type workflow_id :: String.t()
  @type event_data :: map()

  # Public API

  @doc """
  Executes a web workflow step.

  Routes the step to the appropriate web operation based on the step's data.

  ## Parameters

  - `step` - Web workflow step
  - `context` - Workflow context including previous results

  ## Returns

  - `{:ok, result}` - Operation succeeded
  - `{:error, reason}` - Operation failed

  ## Examples

      iex> step = %Step{
      ...>   type: :web,
      ...>   data: %{
      ...>     operation: :broadcast,
      ...>     topic: "workflow:123",
      ...>     event: :workflow_started,
      ...>     data: %{name: "test"}
      ...>   }
      ...> }
      iex> WebBridge.execute_step(step, %{})
      {:ok, %{operation: :broadcast, success: true}}

  """
  @spec execute_step(Step.t(), map()) :: {:ok, term()} | {:error, term()}
  def execute_step(%Step{type: :web, data: data} = step, context) do
    Logger.debug("WebBridge executing step",
      step_id: step.id,
      operation: Map.get(data, :operation)
    )

    result =
      case Map.get(data, :operation) do
        :broadcast ->
          :ok = broadcast(Map.get(data, :topic), Map.get(data, :event), Map.get(data, :data))

          {:ok,
           %{operation: :broadcast, topic: Map.get(data, :topic), event: Map.get(data, :event)}}

        :broadcast_workflow_event ->
          :ok =
            broadcast_workflow_event(
              Map.get(data, :workflow_id),
              Map.get(data, :event_type),
              Map.get(data, :data)
            )

          {:ok, %{operation: :broadcast_workflow_event, workflow_id: Map.get(data, :workflow_id)}}

        :update_dashboard ->
          update_dashboard(Map.get(data, :dashboard_type), Map.get(data, :metrics))

        :subscribe ->
          :ok = subscribe_to_topic(Map.get(data, :topic))
          {:ok, %{operation: :subscribe, topic: Map.get(data, :topic)}}

        op ->
          {:error, {:unsupported_operation, op}}
      end

    emit_telemetry(
      [:web_bridge, :operation, :complete],
      %{},
      %{step_id: step.id, operation: Map.get(data, :operation), context: context}
    )

    result
  end

  @doc """
  Broadcasts a workflow event to all subscribers.

  ## Parameters

  - `workflow_id` - Workflow identifier
  - `event_type` - Type of event (atom)
  - `data` - Event data (map)

  ## Examples

      iex> WebBridge.broadcast_workflow_event("wf-123", :workflow_started, %{steps: 5})
      :ok

  """
  @spec broadcast_workflow_event(workflow_id(), event_type(), event_data()) :: :ok
  def broadcast_workflow_event(workflow_id, event_type, data \\ %{}) do
    topic = "workflow:#{workflow_id}"

    _event = %{
      type: event_type,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(@pubsub_name, topic, {:workflow_event, event_type, data})

    Logger.debug("Workflow event broadcast",
      workflow_id: workflow_id,
      event_type: event_type,
      topic: topic
    )

    :ok
  end

  @doc """
  Broadcasts a generic event to specified topic.

  ## Parameters

  - `topic` - PubSub topic string
  - `event` - Event identifier (atom)
  - `data` - Event payload (map)

  ## Examples

      iex> WebBridge.broadcast("custom:topic", :data_updated, %{count: 100})
      :ok

  """
  @spec broadcast(String.t(), atom(), map()) :: :ok
  def broadcast(topic, event, data \\ %{}) do
    Phoenix.PubSub.broadcast(@pubsub_name, topic, {event, data})

    Logger.debug("Event broadcast", topic: topic, event: event)

    :ok
  end

  @doc """
  Subscribes current process to workflow updates.

  ## Parameters

  - `workflow_id` - Workflow identifier to subscribe to

  ## Returns

  - `:ok` - Successfully subscribed
  - `{:error, reason}` - Subscription failed

  ## Examples

      iex> WebBridge.subscribe_to_workflow("workflow-123")
      :ok

  """
  @spec subscribe_to_workflow(workflow_id()) :: :ok | {:error, term()}
  def subscribe_to_workflow(workflow_id) do
    topic = "workflow:#{workflow_id}"
    Phoenix.PubSub.subscribe(@pubsub_name, topic)
  end

  @doc """
  Subscribes current process to generic topic.

  ## Parameters

  - `topic` - PubSub topic to subscribe to

  ## Examples

      iex> WebBridge.subscribe_to_topic("custom:topic")
      :ok

  """
  @spec subscribe_to_topic(String.t()) :: :ok | {:error, term()}
  def subscribe_to_topic(topic) do
    Phoenix.PubSub.subscribe(@pubsub_name, topic)
  end

  @doc """
  Unsubscribes current process from workflow updates.

  ## Parameters

  - `workflow_id` - Workflow identifier to unsubscribe from

  ## Examples

      iex> WebBridge.unsubscribe_from_workflow("workflow-123")
      :ok

  """
  @spec unsubscribe_from_workflow(workflow_id()) :: :ok
  def unsubscribe_from_workflow(workflow_id) do
    topic = "workflow:#{workflow_id}"
    Phoenix.PubSub.unsubscribe(@pubsub_name, topic)
  end

  @doc """
  Updates a dashboard with new metrics.

  Broadcasts dashboard-specific events for real-time UI updates.

  ## Parameters

  - `dashboard_type` - Dashboard identifier (`:performance`, `:health`, `:analytics`)
  - `metrics` - Metrics map to update

  ## Examples

      iex> WebBridge.update_dashboard(:performance, %{latency_ms: 120, throughput: 5000})
      {:ok, %{dashboard: :performance, updated: true}}

  """
  @spec update_dashboard(atom(), map()) :: {:ok, map()} | {:error, term()}
  def update_dashboard(dashboard_type, metrics) do
    topic = "dashboard:#{dashboard_type}"

    _event = %{
      type: :metrics_update,
      metrics: metrics,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(@pubsub_name, topic, {:dashboard_update, metrics})

    Logger.debug("Dashboard updated", dashboard: dashboard_type, metrics: Map.keys(metrics))

    {:ok, %{dashboard: dashboard_type, updated: true, metrics_count: map_size(metrics)}}
  end

  @doc """
  Broadcasts workflow progress update.

  ## Parameters

  - `workflow_id` - Workflow identifier
  - `progress` - Progress information map

  ## Examples

      iex> WebBridge.broadcast_progress("wf-123", %{
      ...>   completed_steps: 3,
      ...>   total_steps: 5,
      ...>   percentage: 60.0
      ...> })
      :ok

  """
  @spec broadcast_progress(workflow_id(), map()) :: :ok
  def broadcast_progress(workflow_id, progress) do
    broadcast_workflow_event(workflow_id, :workflow_progress, progress)
  end

  @doc """
  Broadcasts step completion event.

  ## Parameters

  - `workflow_id` - Workflow identifier
  - `step_id` - Completed step identifier
  - `result` - Step result data

  ## Examples

      iex> WebBridge.broadcast_step_completed("wf-123", "step-1", %{success: true})
      :ok

  """
  @spec broadcast_step_completed(workflow_id(), String.t(), map()) :: :ok
  def broadcast_step_completed(workflow_id, step_id, result) do
    data = %{
      step_id: step_id,
      result: result,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    broadcast_workflow_event(workflow_id, :workflow_step_completed, data)
  end

  @doc """
  Broadcasts workflow completion event.

  ## Parameters

  - `workflow_id` - Workflow identifier
  - `final_result` - Final workflow result

  ## Examples

      iex> WebBridge.broadcast_workflow_completed("wf-123", %{success: true, duration_ms: 5000})
      :ok

  """
  @spec broadcast_workflow_completed(workflow_id(), map()) :: :ok
  def broadcast_workflow_completed(workflow_id, final_result) do
    broadcast_workflow_event(workflow_id, :workflow_completed, final_result)
  end

  @doc """
  Broadcasts workflow failure event.

  ## Parameters

  - `workflow_id` - Workflow identifier
  - `error` - Error information

  ## Examples

      iex> WebBridge.broadcast_workflow_failed("wf-123", %{reason: "timeout", step: "step-3"})
      :ok

  """
  @spec broadcast_workflow_failed(workflow_id(), map()) :: :ok
  def broadcast_workflow_failed(workflow_id, error) do
    broadcast_workflow_event(workflow_id, :workflow_failed, error)
  end

  # Private Helpers

  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :cross_domain | event_name],
      measurements,
      metadata
    )
  end
end
