defmodule PrismaticTrinityNexusWeb.InvestigationDashboardLive do
  @moduledoc """
  Real-time investigation dashboard with zero-latency updates.

  Provides:
  - Live OSINT source progress tracking
  - Real-time AI analysis insights
  - Agent coordination status
  - Evidence correlation visualization
  - Timeline reconstruction
  """

  use PrismaticTrinityNexusWeb, :live_view
  require Logger

  # Investigation module used via PrismaticTrinityNexus facade

  @refresh_interval 1_000

  def mount(%{"investigation_id" => investigation_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to investigation updates
      Phoenix.PubSub.subscribe(
        PrismaticTrinityNexus.PubSub,
        "investigation:#{investigation_id}"
      )

      # Subscribe to OSINT results
      Phoenix.PubSub.subscribe(
        PrismaticTrinityNexus.PubSub,
        "osint_results:#{investigation_id}"
      )

      # Subscribe to AI insights
      Phoenix.PubSub.subscribe(
        PrismaticTrinityNexus.PubSub,
        "ai_insights:#{investigation_id}"
      )

      # Schedule periodic refresh
      schedule_refresh()
    end

    case PrismaticTrinityNexus.get_investigation(investigation_id) do
      {:ok, investigation} ->
        status = PrismaticTrinityNexus.investigation_status(investigation_id)

        socket =
          socket
          |> assign(:investigation, investigation)
          |> assign(:status, status)
          |> assign(:osint_results, [])
          |> assign(:ai_insights, [])
          |> assign(:timeline_events, [])
          |> assign(:active_sources, %{})
          |> assign(:correlation_network, %{})
          |> assign(:evidence_score, 0.0)
          |> assign(:confidence_level, 0.0)
          |> assign(:last_update, DateTime.utc_now())

        {:ok, socket}

      {:error, _reason} ->
        {:ok,
         socket
         |> put_flash(:error, "Investigation not found")
         |> redirect(to: "/investigations")}
    end
  end

  def mount(_params, _session, socket) do
    # Default mount without investigation_id - show investigations list
    investigations = list_active_investigations()

    socket =
      socket
      |> assign(:investigations, investigations)
      |> assign(:mode, :list)

    {:ok, socket}
  end

  def handle_info(:refresh, socket) do
    if socket.assigns[:investigation] do
      investigation_id = socket.assigns.investigation.id
      status = PrismaticTrinityNexus.investigation_status(investigation_id)

      socket =
        socket
        |> assign(:status, status)
        |> assign(:last_update, DateTime.utc_now())

      schedule_refresh()
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:investigation_update, investigation_id, update_type, data}, socket) do
    Logger.info("Investigation update: #{investigation_id} - #{update_type}")

    socket = case update_type do
      :osint_result ->
        update_osint_results(socket, data)

      :ai_insight ->
        update_ai_insights(socket, data)

      :agent_status ->
        update_agent_status(socket, data)

      :correlation_detected ->
        update_correlation_network(socket, data)

      _ ->
        socket
    end

    {:noreply, assign(socket, :last_update, DateTime.utc_now())}
  end

  def handle_info({:osint_result, source_name, result}, socket) do
    Logger.debug("OSINT result from #{source_name}")

    socket =
      socket
      |> update_osint_results(result)
      |> add_timeline_event("OSINT", "#{source_name} completed", result)

    {:noreply, socket}
  end

  def handle_info({:ai_insight, insight}, socket) do
    Logger.debug("AI insight received")

    socket =
      socket
      |> update_ai_insights(insight)
      |> add_timeline_event("AI", "New insight", insight)
      |> update_confidence_score(insight)

    {:noreply, socket}
  end

  @valid_investigation_types ~w(quick standard comprehensive deep targeted)

  def handle_event("start_investigation", %{"target" => target, "type" => type}, socket) do
    case safe_investigation_type(type) do
      {:ok, type_atom} ->
        start_investigation_with_type(socket, target, type_atom)

      {:error, :invalid_type} ->
        {:noreply, put_flash(socket, :error, "Invalid investigation type: #{type}")}
    end
  end

  def handle_event("stop_investigation", _params, socket) do
    if investigation = socket.assigns[:investigation] do
      PrismaticTrinityNexus.stop_investigation(investigation.id)

      {:noreply,
       socket
       |> put_flash(:info, "Investigation stopped")
       |> push_navigate(to: "/investigations")}
    else
      {:noreply, socket}
    end
  end

  def handle_event("refresh_dashboard", _params, socket) do
    if investigation = socket.assigns[:investigation] do
      investigation_id = investigation.id
      status = PrismaticTrinityNexus.investigation_status(investigation_id)

      socket =
        socket
        |> assign(:status, status)
        |> assign(:last_update, DateTime.utc_now())

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  # Private helper functions

  defp safe_investigation_type(type) when type in @valid_investigation_types do
    {:ok, String.to_existing_atom(type)}
  end

  defp safe_investigation_type(_type), do: {:error, :invalid_type}

  defp start_investigation_with_type(socket, target, type_atom) do
    case PrismaticTrinityNexus.start_investigation(target, type_atom) do
      {:ok, investigation} ->
        {:noreply,
         socket
         |> put_flash(:info, "Investigation started for #{target}")
         |> push_navigate(to: "/investigations/#{investigation.id}")}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to start investigation: #{inspect(reason)}")}
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp list_active_investigations do
    # Mock implementation - in real version, this would query active investigations
    []
  end

  defp update_osint_results(socket, result) do
    current_results = socket.assigns.osint_results
    new_results = [result | current_results] |> Enum.take(50) # Keep last 50 results

    assign(socket, :osint_results, new_results)
  end

  defp update_ai_insights(socket, insight) do
    current_insights = socket.assigns.ai_insights
    new_insights = [insight | current_insights] |> Enum.take(20) # Keep last 20 insights

    assign(socket, :ai_insights, new_insights)
  end

  defp update_agent_status(socket, status_data) do
    current_status = socket.assigns.status
    updated_status = Map.merge(current_status, status_data)

    assign(socket, :status, updated_status)
  end

  defp update_correlation_network(socket, correlation_data) do
    current_network = socket.assigns.correlation_network
    updated_network = merge_correlation_data(current_network, correlation_data)

    assign(socket, :correlation_network, updated_network)
  end

  defp add_timeline_event(socket, category, description, data) do
    event = %{
      id: generate_event_id(),
      timestamp: DateTime.utc_now(),
      category: category,
      description: description,
      data: data
    }

    current_timeline = socket.assigns.timeline_events
    new_timeline = [event | current_timeline] |> Enum.take(100) # Keep last 100 events

    assign(socket, :timeline_events, new_timeline)
  end

  defp update_confidence_score(socket, insight) do
    current_confidence = socket.assigns.confidence_level
    insight_confidence = Map.get(insight, :confidence, 0.0)

    # Weighted average of confidence scores
    new_confidence = (current_confidence * 0.8) + (insight_confidence * 0.2)

    socket
    |> assign(:confidence_level, new_confidence)
    |> update_evidence_score(insight)
  end

  defp update_evidence_score(socket, insight) do
    current_score = socket.assigns.evidence_score
    insight_score = calculate_insight_score(insight)

    new_score = current_score + insight_score

    assign(socket, :evidence_score, new_score)
  end

  defp calculate_insight_score(insight) do
    # Score based on insight quality and confidence
    base_score = Map.get(insight, :confidence, 0.0) * 10
    insights_count = length(Map.get(insight, :insights, []))
    correlations_count = length(Map.get(insight, :correlations, []))

    base_score + (insights_count * 2) + (correlations_count * 5)
  end

  defp merge_correlation_data(current_network, new_correlation) do
    # Simple merge - in real implementation, this would build a graph
    Map.merge(current_network, new_correlation)
  end

  defp generate_event_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp format_timestamp(timestamp) do
    timestamp
    |> DateTime.to_time()
    |> Time.to_string()
    |> String.slice(0, 8)
  end

  defp format_confidence(confidence) when is_float(confidence) do
    "#{round(confidence * 100)}%"
  end
  defp format_confidence(_), do: "N/A"

  defp source_status_class(status) do
    case status do
      :completed -> "bg-green-100 text-green-800"
      :active -> "bg-blue-100 text-blue-800"
      :pending -> "bg-yellow-100 text-yellow-800"
      :failed -> "bg-red-100 text-red-800"
      _ -> "bg-gray-100 text-gray-800"
    end
  end

  defp progress_percentage(completed, total) when total > 0 do
    round(completed / total * 100)
  end
  defp progress_percentage(_, _), do: 0
end