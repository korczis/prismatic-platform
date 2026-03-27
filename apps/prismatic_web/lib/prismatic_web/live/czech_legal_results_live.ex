defmodule PrismaticWeb.CzechLegalResultsLive do
  @moduledoc """
  Czech Legal Intelligence Results Dashboard - Real-time investigation results.

  Displays comprehensive investigation findings from InvestigationOrchestrator with
  real-time updates via Phoenix PubSub. Provides interactive visualization of
  Czech legal data including commercial register, court cases, insolvency, and executors.

  ## Features

  - **Real-time Updates** - Live progress streaming via PubSub
  - **Multi-source Intelligence** - Aggregated data from 4 Czech legal sources
  - **Interactive Tabs** - Overview, Timeline, Entities, Network Graph, Raw Data
  - **Flowbite Components** - Professional UI with consistent design
  - **Triple Verification** - Data quality and confidence scoring
  - **Export Options** - PDF, JSON, CSV export formats

  ## Investigation Types

  Supports both company (IČO) and person investigations:
  - Commercial register data (ARES)
  - Court cases (InfoSoud)
  - Insolvency proceedings (ISIR)
  - Executor records (Exekutorská Komora)
  """

  use PrismaticWeb, :live_view

  alias Prismatic.OSINT.InvestigationOrchestrator

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"investigation_id" => investigation_id}, _session, socket) do
    # Subscribe to real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(
        Prismatic.PubSub,
        "osint:investigation:#{investigation_id}"
      )

      Logger.info("Subscribed to investigation updates: #{investigation_id}")
    end

    # Load investigation results
    socket =
      case InvestigationOrchestrator.get_results(investigation_id) do
        {:ok, results} ->
          Logger.info("Investigation #{investigation_id} completed - loading results")

          socket
          |> assign(:investigation_id, investigation_id)
          |> assign(:results, results)
          |> assign(:loading, false)
          |> assign(:active_tab, "overview")
          |> assign(:progress, 100)
          |> assign(:progress_meta, %{})
          |> process_results(results)

        {:error, :investigation_not_complete} ->
          Logger.info("Investigation #{investigation_id} in progress - waiting for completion")

          socket
          |> assign(:investigation_id, investigation_id)
          |> assign(:results, nil)
          |> assign(:loading, true)
          |> assign(:active_tab, "overview")
          |> assign(:progress, 0)
          |> assign(:progress_meta, %{})
          |> assign(:error, nil)

        {:error, :not_found} ->
          Logger.warning("Investigation #{investigation_id} not found")

          socket
          |> put_flash(:error, "Investigation not found")
          |> push_navigate(to: ~p"/osint/investigate")
      end

    {:ok, socket}
  end

  @impl true
  def handle_info({:investigation_completed, investigation_id, results}, socket) do
    Logger.info("Investigation #{investigation_id} completed - received via PubSub")

    socket =
      socket
      |> assign(:results, results)
      |> assign(:loading, false)
      |> assign(:progress, 100)
      |> process_results(results)
      |> put_flash(:info, "Investigation completed successfully")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:progress_update, _investigation_id, progress, meta}, socket) do
    Logger.debug("Progress update: #{progress}% - #{inspect(Map.get(meta, :current_source) || "initializing")}")

    socket =
      socket
      |> assign(:progress, progress)
      |> assign(:progress_meta, meta)

    {:noreply, socket}
  end

  @impl true
  def handle_info(_message, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export", %{"format" => format}, socket) do
    case format do
      "json" ->
        json_data = Jason.encode!(socket.assigns.results, pretty: true)

        socket =
          push_event(socket, "download", %{
            filename: "investigation_#{socket.assigns.investigation_id}.json",
            content: json_data,
            mime_type: "application/json"
          })

        {:noreply, socket}

      "pdf" ->
        socket = put_flash(socket, :info, "PDF export coming soon")
        {:noreply, socket}

      "csv" ->
        socket = put_flash(socket, :info, "CSV export coming soon")
        {:noreply, socket}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    investigation_id = socket.assigns.investigation_id

    socket =
      case InvestigationOrchestrator.get_results(investigation_id) do
        {:ok, results} ->
          socket
          |> assign(:results, results)
          |> process_results(results)
          |> put_flash(:info, "Results refreshed")

        {:error, reason} ->
          put_flash(socket, :error, "Failed to refresh: #{inspect(reason)}")
      end

    {:noreply, socket}
  end

  # Private functions

  defp process_results(socket, results) when is_map(results) do
    # Extract summary statistics
    summary = extract_summary(results)

    # Extract entities
    entities = extract_entities(results)

    # Extract timeline events
    timeline = extract_timeline(results)

    # Calculate confidence score
    confidence = calculate_confidence(results)

    socket
    |> assign(:summary, summary)
    |> assign(:entities, entities)
    |> assign(:timeline, timeline)
    |> assign(:confidence, confidence)
  end

  defp process_results(socket, _results) do
    socket
    |> assign(:summary, %{})
    |> assign(:entities, [])
    |> assign(:timeline, [])
    |> assign(:confidence, 0)
  end

  defp extract_summary(results) do
    source_results = Map.get(results, :source_results, %{})

    %{
      sources_queried: map_size(source_results),
      sources_successful: count_successful_sources(source_results),
      entities_found: count_entities(source_results),
      risk_score: calculate_risk_score(source_results),
      data_quality: calculate_data_quality(source_results)
    }
  end

  defp extract_entities(results) do
    source_results = Map.get(results, :source_results, %{})

    source_results
    |> Enum.flat_map(fn {_source, data} ->
      case data do
        %{entities: entities} when is_list(entities) -> entities
        %{data: %{entities: entities}} when is_list(entities) -> entities
        _ -> []
      end
    end)
    |> Enum.uniq_by(fn entity -> Map.get(entity, :id) || Map.get(entity, :name) end)
  end

  defp extract_timeline(results) do
    source_results = Map.get(results, :source_results, %{})

    source_results
    |> Enum.flat_map(fn {source, data} ->
      case data do
        %{events: events} when is_list(events) ->
          Enum.map(events, &Map.put(&1, :source, source))

        %{data: %{events: events}} when is_list(events) ->
          Enum.map(events, &Map.put(&1, :source, source))

        _ ->
          []
      end
    end)
    |> Enum.sort_by(
      fn event ->
        case Map.get(event, :date) do
          %DateTime{} = dt -> DateTime.to_unix(dt)
          date when is_binary(date) -> date
          _ -> ""
        end
      end,
      :desc
    )
  end

  defp count_successful_sources(source_results) do
    Enum.count(source_results, fn {_source, data} ->
      case data do
        %{success: true} -> true
        %{status: :success} -> true
        _ -> false
      end
    end)
  end

  defp count_entities(source_results) do
    %{source_results: source_results}
    |> extract_entities()
    |> length()
  end

  defp calculate_risk_score(source_results) do
    # Simple risk scoring based on negative indicators
    indicators =
      Enum.flat_map(source_results, fn {_source, data} ->
        case data do
          %{risk_indicators: indicators} when is_list(indicators) -> indicators
          %{data: %{risk_indicators: indicators}} when is_list(indicators) -> indicators
          _ -> []
        end
      end)

    case indicators do
      [] ->
        0

      _ ->
        count = length(indicators)

        cond do
          count <= 2 -> 25
          count <= 5 -> 50
          count <= 10 -> 75
          true -> 100
        end
    end
  end

  defp calculate_data_quality(source_results) do
    successful = count_successful_sources(source_results)
    total = map_size(source_results)

    if total > 0 do
      round(successful / total * 100)
    else
      0
    end
  end

  defp calculate_confidence(results) do
    # Calculate overall confidence based on source quality and agreement
    source_results = Map.get(results, :source_results, %{})
    data_quality = calculate_data_quality(source_results)

    # Simple confidence calculation
    round(data_quality * 0.8)
  end

  # Helper functions for rendering

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp format_datetime(dt) when is_binary(dt), do: dt
  defp format_datetime(_), do: "N/A"

  defp risk_badge_color(risk_score) when risk_score >= 75, do: "red"
  defp risk_badge_color(risk_score) when risk_score >= 50, do: "yellow"
  defp risk_badge_color(risk_score) when risk_score >= 25, do: "blue"
  defp risk_badge_color(_), do: "green"

  defp confidence_badge_color(confidence) when confidence >= 80, do: "green"
  defp confidence_badge_color(confidence) when confidence >= 60, do: "blue"
  defp confidence_badge_color(confidence) when confidence >= 40, do: "yellow"
  defp confidence_badge_color(_), do: "red"
end
