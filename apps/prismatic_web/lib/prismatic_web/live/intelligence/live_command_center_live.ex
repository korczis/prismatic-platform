# TACH:EXEMPT - LiveView UI module, defensive mount fix only
defmodule PrismaticWeb.Intelligence.LiveCommandCenterLive do
  @moduledoc """
  LiveView Intelligence Command Center for real-time intelligence orchestration.

  Features:
  - Real-time intelligence stream visualization
  - Cross-system correlation dashboard
  - Active investigation management
  - Threat level monitoring
  - Workflow orchestration controls
  - Event replay and historical analysis
  """

  use PrismaticWeb, :live_view

  require Logger

  # Safe runtime wrappers for optional PrismaticLiveIntelligence modules
  # These modules may not be compiled yet; calls are guarded with Code.ensure_loaded?/function_exported?

  defp safe_call(module, function, args, default) do
    if Code.ensure_loaded?(module) and function_exported?(module, function, length(args)) do
      apply(module, function, args)
    else
      default
    end
  end

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to live intelligence events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "live_intelligence:global")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "live_intelligence:correlations")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "live_intelligence:patterns")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "live_intelligence:workflows")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "live_intelligence:threat_changes")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "live_intelligence:critical_threats")
    end

    # Stats come from optional GenServer modules; each call has a 5s default
    # timeout. Running 4× during the dead-render path makes initial HTTP
    # response take ~12s. Defer to the connected-mount pass so dead-render
    # is fast (<100ms); the LV socket reconnect picks up the real values.
    {orchestrator_stats, correlator_stats, workflow_stats, threat_stats} =
      if connected?(socket) do
        try do
          {
            safe_stats(PrismaticLiveIntelligence.LiveOrchestrator),
            safe_stats(PrismaticLiveIntelligence.EventCorrelator),
            safe_stats(PrismaticLiveIntelligence.AdaptiveWorkflow),
            safe_stats(PrismaticLiveIntelligence.ThreatAssessment)
          }
        rescue
          e ->
            Logger.warning("LiveCommandCenterLive mount data load failed: #{inspect(e)}")
            {%{}, %{}, %{}, %{}}
        end
      else
        {%{}, %{}, %{}, %{}}
      end

    socket =
      socket
      |> assign(:page_title, "Live Intelligence Command Center")
      |> assign(:active_tab, "overview")
      |> assign(:auto_refresh, true)
      |> assign(:orchestrator_stats, orchestrator_stats)
      |> assign(:correlator_stats, correlator_stats)
      |> assign(:workflow_stats, workflow_stats)
      |> assign(:threat_stats, threat_stats)
      |> assign(:active_sessions, [])
      |> assign(:recent_events, [])
      |> assign(:correlations, [])
      |> assign(:patterns, [])
      |> assign(:threat_levels, %{})
      |> assign(:active_workflows, [])
      |> assign(:event_filter, %{
        stream_type: "all",
        severity: "all",
        session_id: nil
      })
      |> assign(:selected_session_id, nil)
      |> assign(:session_details, %{})
      |> assign(:new_session_form, %{
        entity_type: "company",
        entity_identifier: "",
        monitoring_streams: ["osint", "dd", "security"],
        correlation_rules: [],
        auto_escalation: true
      })

    # Schedule periodic updates
    if connected?(socket) do
      :timer.send_interval(5000, self(), :refresh_data)
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"tab" => tab}, _uri, socket) when tab in ~w(overview sessions correlations workflows threats) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    # push_navigate (not push_patch) because /intelligence/live may live in a
    # different live_session than the one currently mounted (Phoenix routes
    # group LiveViews into live_sessions; push_patch only works within the
    # same group). push_navigate triggers a clean re-mount which works across
    # live_session boundaries — slight UX cost (full re-render) but no crash.
    # Original error: `cannot push_patch/2 to URI ... because the given path
    # does not point to the current root view`.
    {:noreply, push_navigate(socket, to: ~p"/intelligence/live?tab=#{tab}")}
  end

  @impl true
  def handle_event("toggle_auto_refresh", _params, socket) do
    {:noreply, assign(socket, :auto_refresh, !socket.assigns.auto_refresh)}
  end

  @impl true
  def handle_event("start_session", _params, socket) do
    form_data = socket.assigns.new_session_form

    session_config = %{
      entity: %{
        type: String.to_existing_atom(form_data.entity_type),
        identifier: form_data.entity_identifier
      },
      monitoring_streams: Enum.map(form_data.monitoring_streams, &String.to_existing_atom/1),
      correlation_rules: form_data.correlation_rules,
      auto_escalation: form_data.auto_escalation
    }

    case safe_call(PrismaticLiveIntelligence, :start_live_session, [session_config], {:error, :module_not_available}) do
      {:ok, session_id} ->
        # Subscribe to session-specific events
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "live_intelligence:session:#{session_id}")

        socket =
          socket
          |> put_flash(:info, "Live intelligence session started: #{session_id}")
          |> assign(:selected_session_id, session_id)
          |> assign(:new_session_form, %{
            entity_type: "company",
            entity_identifier: "",
            monitoring_streams: ["osint", "dd", "security"],
            correlation_rules: [],
            auto_escalation: true
          })

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start session: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("update_session_form", %{"field" => field, "value" => value}, socket) do
    form = socket.assigns.new_session_form

    updated_form =
      case field do
        "entity_type" -> %{form | entity_type: value}
        "entity_identifier" -> %{form | entity_identifier: value}
        "auto_escalation" -> %{form | auto_escalation: value == "true"}
        _ -> form
      end

    {:noreply, assign(socket, :new_session_form, updated_form)}
  end

  @impl true
  def handle_event("update_monitoring_streams", %{"streams" => streams}, socket) do
    form = socket.assigns.new_session_form
    updated_form = %{form | monitoring_streams: streams}
    {:noreply, assign(socket, :new_session_form, updated_form)}
  end

  @impl true
  def handle_event("select_session", %{"session_id" => session_id}, socket) do
    # Get session details
    case safe_call(PrismaticLiveIntelligence, :get_live_session, [session_id], {:error, :module_not_available}) do
      {:ok, session_data} ->
        # Get additional session information
        {:ok, correlations} =
          safe_call(PrismaticLiveIntelligence.EventCorrelator, :get_correlations, [session_id], {:ok, []})

        {:ok, event_history} =
          safe_call(PrismaticLiveIntelligence.EventCorrelator, :get_event_history, [session_id, 50, nil], {:ok, []})

        {:ok, predictions} = safe_call(PrismaticLiveIntelligence.ThreatAssessment, :predict, [session_id], {:ok, []})

        session_details = %{
          session_data: session_data,
          correlations: correlations,
          event_history: event_history,
          threat_predictions: predictions
        }

        {:noreply,
         socket
         |> assign(:selected_session_id, session_id)
         |> assign(:session_details, session_details)}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Session not found")}
    end
  end

  @impl true
  def handle_event("stop_session", %{"session_id" => session_id}, socket) do
    case safe_call(
           PrismaticLiveIntelligence.LiveOrchestrator,
           :stop_session,
           [session_id],
           {:error, :module_not_available}
         ) do
      :ok ->
        {:noreply, put_flash(socket, :info, "Session stopped: #{session_id}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to stop session: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("update_event_filter", %{"filter" => filter_params}, socket) do
    current_filter = socket.assigns.event_filter
    updated_filter = Map.merge(current_filter, filter_params)
    {:noreply, assign(socket, :event_filter, updated_filter)}
  end

  @impl true
  def handle_event("trigger_test_event", _params, socket) do
    test_event = %{
      type: :test_intelligence_event,
      entity: %{type: :company, identifier: "Test Entity #{:rand.uniform(1000)}"},
      severity: Enum.random([:low, :medium, :high, :critical]),
      confidence: :rand.uniform(),
      test_data: %{
        source: "command_center",
        generated_at: System.system_time(:millisecond)
      }
    }

    safe_call(PrismaticLiveIntelligence, :inject_test_event, [test_event], :ok)

    {:noreply, put_flash(socket, :info, "Test event injected")}
  end

  # PubSub event handlers
  @impl true
  def handle_info({:session_started, session_id, data}, socket) do
    Logger.info("New live intelligence session started: #{session_id}")

    socket =
      update(socket, :recent_events, fn events ->
        event = %{
          type: :session_started,
          session_id: session_id,
          data: data,
          timestamp: System.system_time(:millisecond)
        }

        [event | Enum.take(events, 49)]
      end)

    {:noreply, refresh_statistics(socket)}
  end

  @impl true
  def handle_info({:correlation_detected, session_id, correlation}, socket) do
    Logger.info("Correlation detected for session: #{session_id}")

    socket =
      socket
      |> update(:correlations, fn correlations ->
        [correlation | Enum.take(correlations, 99)]
      end)
      |> update(:recent_events, fn events ->
        event = %{
          type: :correlation_detected,
          session_id: session_id,
          correlation: correlation,
          timestamp: System.system_time(:millisecond)
        }

        [event | Enum.take(events, 49)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:pattern_detected, session_id, pattern}, socket) do
    Logger.info("Pattern detected for session: #{session_id}")

    socket =
      socket
      |> update(:patterns, fn patterns ->
        [pattern | Enum.take(patterns, 99)]
      end)
      |> update(:recent_events, fn events ->
        event = %{
          type: :pattern_detected,
          session_id: session_id,
          pattern: pattern,
          timestamp: System.system_time(:millisecond)
        }

        [event | Enum.take(events, 49)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:workflow_executed, session_id, workflow, results}, socket) do
    Logger.info("Workflow executed for session: #{session_id}")

    socket =
      socket
      |> update(:active_workflows, fn workflows ->
        [%{workflow: workflow, results: results, session_id: session_id} | Enum.take(workflows, 19)]
      end)
      |> update(:recent_events, fn events ->
        event = %{
          type: :workflow_executed,
          session_id: session_id,
          workflow_name: workflow.workflow_name,
          timestamp: System.system_time(:millisecond)
        }

        [event | Enum.take(events, 49)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:threat_level_changed, event_data}, socket) do
    Logger.info("Threat level changed: #{event_data.old_threat_level} -> #{event_data.new_threat_level}")

    socket =
      socket
      |> update(:threat_levels, fn levels ->
        Map.put(levels, event_data.session_id, event_data.new_threat_level)
      end)
      |> update(:recent_events, fn events ->
        event = %{
          type: :threat_level_changed,
          session_id: event_data.session_id,
          old_level: event_data.old_threat_level,
          new_level: event_data.new_threat_level,
          timestamp: event_data.changed_at
        }

        [event | Enum.take(events, 49)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:critical_threat_detected, event_data}, socket) do
    Logger.warning("Critical threat detected for session: #{event_data.session_id}")

    socket =
      socket
      |> put_flash(:error, "CRITICAL THREAT DETECTED - Session: #{event_data.session_id}")
      |> update(:recent_events, fn events ->
        event = %{
          type: :critical_threat,
          session_id: event_data.session_id,
          threat_level: event_data.new_threat_level,
          timestamp: event_data.changed_at
        }

        [event | Enum.take(events, 49)]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    if socket.assigns.auto_refresh do
      {:noreply, refresh_statistics(socket)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_message, socket) do
    {:noreply, socket}
  end

  # Private functions
  defp refresh_statistics(socket) do
    orchestrator_stats = safe_stats(PrismaticLiveIntelligence.LiveOrchestrator)
    correlator_stats = safe_stats(PrismaticLiveIntelligence.EventCorrelator)
    workflow_stats = safe_stats(PrismaticLiveIntelligence.AdaptiveWorkflow)
    threat_stats = safe_stats(PrismaticLiveIntelligence.ThreatAssessment)

    socket
    |> assign(:orchestrator_stats, orchestrator_stats)
    |> assign(:correlator_stats, correlator_stats)
    |> assign(:workflow_stats, workflow_stats)
    |> assign(:threat_stats, threat_stats)
  rescue
    error ->
      Logger.error("Failed to refresh statistics: #{inspect(error)}")
      socket
  end

  defp safe_stats(module) do
    case safe_call(module, :get_statistics, [], {:ok, %{}}) do
      {:ok, stats} when is_map(stats) -> stats
      _ -> %{}
    end
  end

  defp format_duration(nil), do: "N/A"

  defp format_duration(ms) when is_number(ms) do
    cond do
      ms < 1000 -> "#{round(ms)}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      ms < 3_600_000 -> "#{Float.round(ms / 60_000, 1)}m"
      true -> "#{Float.round(ms / 3_600_000, 1)}h"
    end
  end

  defp format_duration(_), do: "N/A"

  defp format_timestamp(nil), do: "N/A"

  defp format_timestamp(timestamp) when is_number(timestamp) do
    datetime = DateTime.from_unix!(timestamp, :millisecond)
    Calendar.strftime(datetime, "%H:%M:%S")
  rescue
    _ -> "N/A"
  end

  defp format_timestamp(_), do: "N/A"

  defp threat_level_color(:critical), do: "bg-red-500"
  defp threat_level_color(:high), do: "bg-orange-500"
  defp threat_level_color(:medium), do: "bg-yellow-500"
  defp threat_level_color(:low), do: "bg-blue-500"
  defp threat_level_color(:very_low), do: "bg-green-500"
  defp threat_level_color(_), do: "bg-gray-500"

  defp threat_level_text_color(:critical), do: "text-red-400"
  defp threat_level_text_color(:high), do: "text-orange-400"
  defp threat_level_text_color(:medium), do: "text-yellow-400"
  defp threat_level_text_color(:low), do: "text-blue-400"
  defp threat_level_text_color(:very_low), do: "text-green-400"
  defp threat_level_text_color(_), do: "text-gray-400"

  defp format_confidence(confidence) when is_number(confidence) do
    "#{Float.round(confidence * 100, 1)}%"
  end

  defp format_confidence(_), do: "N/A"

  # DOCS:NO_DOCTEST_OK - LiveView helper, not suitable for doctest
  @doc "Safely converts a ratio (0.0-1.0) to a percentage."
  @spec safe_percent(term()) :: float()
  def safe_percent(value) when is_number(value), do: Float.round(value * 100.0, 1)
  def safe_percent(_), do: 0.0
end
