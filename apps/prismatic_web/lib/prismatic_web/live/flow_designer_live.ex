defmodule PrismaticWeb.FlowDesignerLive do
  @moduledoc """
  Real-time LLM Flow Visualization with Interactive Flow Designer.

  Provides a visual representation of LLM request flows, showing the path from
  user input through the RuntimeAdapter to provider responses. Features real-time
  updates, interactive node exploration, and comprehensive flow analytics.

  ## Features

  - **Real-time Flow Visualization**: Live updates as LLM requests flow through the system
  - **Interactive Nodes**: Click nodes to explore request/response details
  - **Provider Health Monitoring**: Visual indicators for provider availability
  - **Session Timeline**: Complete session flow history with replay capability
  - **Performance Metrics**: Request latency, throughput, and success rates
  - **Flow Analytics**: Bottleneck identification and optimization suggestions

  ## Usage

      # Navigate to /flow-designer
      # View live LLM request flows
      # Click nodes to inspect details
      # Use timeline controls for replay

  ## Architecture

  - Subscribes to RuntimeAdapter global events for all sessions
  - Uses Phoenix PubSub for real-time flow updates
  - Maintains flow state in LiveView assigns
  - JavaScript hooks for SVG flow diagram interactions
  """

  use PrismaticWeb, :live_view

  alias Prismatic.LLM.RuntimeAdapter

  require Logger

  @flow_nodes [
    %{id: "user_input", label: "User Input", x: 50, y: 200, type: :input},
    %{id: "runtime_adapter", label: "Runtime Adapter", x: 200, y: 200, type: :processor},
    %{id: "ollama", label: "Ollama", x: 350, y: 150, type: :provider},
    %{id: "openai", label: "OpenAI", x: 350, y: 200, type: :provider},
    %{id: "anthropic", label: "Anthropic", x: 350, y: 250, type: :provider},
    %{id: "lm_studio", label: "LM Studio", x: 350, y: 300, type: :provider},
    %{id: "blackboard", label: "Blackboard", x: 500, y: 150, type: :storage},
    %{id: "ui_response", label: "UI Response", x: 500, y: 250, type: :output}
  ]

  @flow_edges [
    %{from: "user_input", to: "runtime_adapter", type: :request},
    %{from: "runtime_adapter", to: "ollama", type: :provider_call},
    %{from: "runtime_adapter", to: "openai", type: :provider_call},
    %{from: "runtime_adapter", to: "anthropic", type: :provider_call},
    %{from: "runtime_adapter", to: "lm_studio", type: :provider_call},
    %{from: "runtime_adapter", to: "blackboard", type: :logging},
    %{from: "ollama", to: "ui_response", type: :response},
    %{from: "openai", to: "ui_response", type: :response},
    %{from: "anthropic", to: "ui_response", type: :response},
    %{from: "lm_studio", to: "ui_response", type: :response},
    %{from: "runtime_adapter", to: "ui_response", type: :broadcast}
  ]

  ## LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to global runtime adapter events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "runtime_adapter:global")
    end

    socket =
      socket
      |> assign(:page_title, "Flow Designer")
      |> assign(:nodes, @flow_nodes)
      |> assign(:edges, @flow_edges)
      |> assign(:active_flows, %{})
      |> assign(:flow_history, [])
      |> assign(:selected_node, nil)
      |> assign(:stats, %{
        total_requests: 0,
        avg_latency: 0,
        success_rate: 100.0,
        active_sessions: 0
      })
      |> assign(:provider_health, %{
        ollama: :unknown,
        openai: :unknown,
        anthropic: :unknown,
        lm_studio: :unknown
      })
      |> load_initial_stats()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  ## Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_node", %{"node_id" => node_id}, socket) do
    node = Enum.find(socket.assigns.nodes, &(&1.id == node_id))
    {:noreply, assign(socket, :selected_node, node)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_selection", _params, socket) do
    {:noreply, assign(socket, :selected_node, nil)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_stats", _params, socket) do
    socket = load_runtime_stats(socket)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_flow_history", _params, socket) do
    # Toggle flow history panel visibility (handled by JavaScript)
    {:noreply, socket}
  end

  ## PubSub Message Handlers

  @impl true
  def handle_info({:runtime_activity, session_id, data}, socket) do
    socket =
      socket
      |> handle_flow_activity(session_id, data)
      |> update_flow_visualization(session_id, data)
      |> add_to_flow_history(session_id, data)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:runtime_response, session_id, response_data}, socket) do
    socket =
      socket
      |> handle_flow_completion(session_id, response_data)
      |> update_stats_from_response(response_data)

    {:noreply, socket}
  end

  ## Private Functions

  defp load_initial_stats(socket) do
    case RuntimeAdapter.get_stats() do
      stats when is_map(stats) ->
        socket
        |> assign(:stats, format_stats(stats))
        |> assign(:provider_health, extract_provider_health(stats))

      _ ->
        socket
    end
  end

  defp load_runtime_stats(socket) do
    case RuntimeAdapter.get_stats() do
      stats when is_map(stats) ->
        assign(socket, :stats, format_stats(stats))

      _ ->
        socket
    end
  end

  defp handle_flow_activity(socket, session_id, data) do
    # Add active flow visualization
    active_flows =
      Map.put(socket.assigns.active_flows, session_id, %{
        session_id: session_id,
        provider: Map.get(data, :provider, :unknown),
        start_time: DateTime.truncate(DateTime.utc_now(), :second),
        status: :active
      })

    assign(socket, :active_flows, active_flows)
  end

  defp update_flow_visualization(socket, session_id, data) do
    # Trigger JavaScript hook to animate flow
    push_event(socket, "flow_update", %{
      session_id: session_id,
      provider: Map.get(data, :provider),
      action: :start_flow,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
  end

  defp handle_flow_completion(socket, session_id, response_data) do
    # Mark flow as complete and remove from active flows
    active_flows = Map.delete(socket.assigns.active_flows, session_id)

    # Trigger completion animation
    socket =
      push_event(socket, "flow_complete", %{
        session_id: session_id,
        provider: Map.get(response_data, :provider),
        duration_ms: Map.get(response_data, :duration_ms, 0),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })

    assign(socket, :active_flows, active_flows)
  end

  defp add_to_flow_history(socket, session_id, data) do
    flow_event = %{
      session_id: session_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      type: :activity,
      data: data
    }

    # Keep last 100 flow events
    flow_history = Enum.take([flow_event | socket.assigns.flow_history], 100)

    assign(socket, :flow_history, flow_history)
  end

  defp update_stats_from_response(socket, response_data) do
    # Update real-time statistics
    current_stats = socket.assigns.stats

    new_stats = %{
      current_stats
      | total_requests: current_stats.total_requests + 1,
        avg_latency:
          calculate_new_average(
            current_stats.avg_latency,
            current_stats.total_requests,
            Map.get(response_data, :duration_ms, 0)
          )
    }

    assign(socket, :stats, new_stats)
  end

  defp format_stats(stats) do
    %{
      total_requests: Map.get(stats, :total_requests, 0),
      avg_latency: calculate_avg_latency(stats),
      success_rate: calculate_success_rate(stats),
      active_sessions: Map.get(stats, :active_sessions, 0)
    }
  end

  defp extract_provider_health(stats) do
    provider_stats = Map.get(stats, :provider_stats, %{})

    Enum.reduce([:ollama, :openai, :anthropic, :lm_studio], %{}, fn provider, acc ->
      health =
        case Map.get(provider_stats, provider) do
          nil -> :unknown
          %{success_rate: rate} when rate > 0.9 -> :healthy
          %{success_rate: rate} when rate > 0.5 -> :degraded
          _ -> :unhealthy
        end

      Map.put(acc, provider, health)
    end)
  end

  defp calculate_avg_latency(stats) do
    provider_stats = Map.get(stats, :provider_stats, %{})

    {total_time, total_requests} =
      Enum.reduce(provider_stats, {0, 0}, fn {_provider, data}, {time_acc, req_acc} ->
        {time_acc + Map.get(data, :avg_time_ms, 0), req_acc + Map.get(data, :requests, 0)}
      end)

    if total_requests > 0, do: round(total_time / total_requests), else: 0
  end

  defp calculate_success_rate(stats) do
    provider_stats = Map.get(stats, :provider_stats, %{})

    {total_success, total_requests} =
      Enum.reduce(provider_stats, {0, 0}, fn {_provider, data}, {success_acc, req_acc} ->
        requests = Map.get(data, :requests, 0)
        success_rate = Map.get(data, :success_rate, 1.0)
        {success_acc + requests * success_rate, req_acc + requests}
      end)

    if total_requests > 0 do
      Float.round(total_success / total_requests * 100, 1)
    else
      100.0
    end
  end

  defp calculate_new_average(current_avg, count, new_value) do
    if count == 0 do
      new_value
    else
      round((current_avg * count + new_value) / (count + 1))
    end
  end

  defp node_status_class(:input), do: "fill-blue-500"
  defp node_status_class(:processor), do: "fill-purple-500"
  defp node_status_class(:provider), do: "fill-green-500"
  defp node_status_class(:storage), do: "fill-yellow-500"
  defp node_status_class(:output), do: "fill-red-500"

  defp provider_health_color(:healthy), do: "text-green-500"
  defp provider_health_color(:degraded), do: "text-yellow-500"
  defp provider_health_color(:unhealthy), do: "text-red-500"
  defp provider_health_color(:unknown), do: "text-gray-400"

  defp provider_health_icon(:healthy), do: "check-circle"
  defp provider_health_icon(:degraded), do: "exclamation-triangle"
  defp provider_health_icon(:unhealthy), do: "x-circle"
  defp provider_health_icon(:unknown), do: "question-mark-circle"
end
