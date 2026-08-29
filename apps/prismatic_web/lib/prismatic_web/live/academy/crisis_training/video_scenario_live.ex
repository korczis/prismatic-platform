defmodule PrismaticWeb.Academy.CrisisTraining.VideoScenarioLive do
  @moduledoc """
  LiveView component for interactive video scenario training.

  Features:
  - Real-time video playback with decision overlays
  - Interactive decision making with time limits
  - Performance tracking and live feedback
  - Integration with Academy progress system
  """
  # Moved here from apps/prismatic_academy, where it used `use Phoenix.LiveView`
  # directly because that domain app does not (and should not) depend on
  # :phoenix_live_view. Now that it lives in the web app it uses the standard
  # PrismaticWeb LiveView conventions.
  use PrismaticWeb, :live_view

  require Logger

  @impl true
  def mount(params, _session, socket) do
    user_id = params["user_id"] || "demo_user"
    scenario_id = params["scenario_id"] || "hostage_negotiation_basic"

    # Subscribe to video scenario events for this user
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "crisis_video:#{user_id}")

    # Start the video scenario engine if not already running
    ensure_engine_started(user_id)

    # Load the scenario
    case CrisisTraining.VideoScenarioEngine.load_scenario(user_id, scenario_id) do
      {:ok, initial_state} ->
        first_segment = get_current_segment_info(user_id)

        socket =
          socket
          |> assign(:user_id, user_id)
          |> assign(:scenario_id, scenario_id)
          |> assign(:scenario_state, initial_state)
          |> assign(:current_segment, first_segment)
          |> assign(:show_decision_overlay, false)
          |> assign(:decision_options, [])
          |> assign(:time_remaining, 0)
          |> assign(:decision_timer_active, false)
          |> assign(:performance_metrics, initial_state.performance_metrics)
          |> assign(:coaching_messages, [])
          |> assign(:page_title, "Crisis Video Scenario: #{scenario_id}")

        {:ok, socket}

      {:error, reason} ->
        Logger.error("Failed to load scenario: #{inspect(reason)}")

        socket =
          socket
          |> put_flash(:error, "Failed to load scenario: #{reason}")
          |> assign(:scenario_loaded, false)

        {:ok, socket}
    end
  end

  @impl true
  def handle_event("video_ready", _params, socket) do
    # Video element is ready for playback
    Logger.info("Video ready for user: #{socket.assigns.user_id}")

    # Start telemetry tracking
    :telemetry.execute(
      [:crisis_training, :video_scenario, :started],
      %{count: 1},
      %{
        user_id: socket.assigns.user_id,
        scenario_id: socket.assigns.scenario_id
      }
    )

    {:noreply, socket}
  end

  @impl true
  def handle_event("video_timeupdate", %{"currentTime" => current_time}, socket) do
    current_time_ms = round(current_time * 1000)

    # Check if we've hit a decision point
    if should_trigger_decision_point?(socket.assigns.current_segment, current_time_ms) do
      socket =
        socket
        |> show_decision_overlay()
        |> start_decision_timer()

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("make_decision", %{"option" => option_id, "confidence" => confidence_str}, socket) do
    confidence = String.to_float(confidence_str || "0.5")

    case CrisisTraining.VideoScenarioEngine.make_decision(
           socket.assigns.user_id,
           option_id,
           confidence
         ) do
      {:ok, updated_state} ->
        # Hide decision overlay
        socket =
          socket
          |> assign(:show_decision_overlay, false)
          |> assign(:decision_timer_active, false)
          |> assign(:scenario_state, updated_state)
          |> assign(:performance_metrics, updated_state.performance_metrics)

        # Push event to load next video segment
        socket =
          push_event(socket, "load_next_segment", %{
            segment_index: updated_state.current_segment
          })

        # Add coaching message if performance indicates need
        socket =
          maybe_add_coaching_message(socket, updated_state.performance_metrics)

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Decision failed: #{inspect(reason)}")

        socket =
          put_flash(socket, :error, "Failed to make decision: #{reason}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("decision_timeout", _params, socket) do
    # Handle decision timeout
    CrisisTraining.VideoScenarioEngine.handle_timeout(socket.assigns.user_id)

    socket =
      socket
      |> assign(:show_decision_overlay, false)
      |> assign(:decision_timer_active, false)
      |> put_flash(:warning, "Time expired! Default option selected.")

    {:noreply, socket}
  end

  @impl true
  def handle_event("complete_scenario", _params, socket) do
    case CrisisTraining.VideoScenarioEngine.complete_scenario(socket.assigns.user_id) do
      {:ok, final_assessment} ->
        socket =
          socket
          |> assign(:scenario_completed, true)
          |> assign(:final_assessment, final_assessment)
          |> put_flash(:info, "Scenario completed! View your performance assessment.")

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Failed to complete scenario: #{inspect(reason)}")

        socket =
          put_flash(socket, :error, "Failed to complete scenario: #{reason}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("restart_scenario", _params, socket) do
    # Reload the current scenario
    case CrisisTraining.VideoScenarioEngine.load_scenario(
           socket.assigns.user_id,
           socket.assigns.scenario_id
         ) do
      {:ok, reset_state} ->
        socket =
          socket
          |> assign(:scenario_state, reset_state)
          |> assign(:scenario_completed, false)
          |> assign(:show_decision_overlay, false)
          |> assign(:performance_metrics, reset_state.performance_metrics)
          |> assign(:coaching_messages, [])
          |> put_flash(:info, "Scenario restarted")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          put_flash(socket, :error, "Failed to restart scenario: #{reason}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("update_timer", %{"time_remaining" => time}, socket) do
    socket = assign(socket, :time_remaining, time)
    {:noreply, socket}
  end

  # PubSub event handlers

  @impl true
  def handle_info({"scenario_loaded", event_data}, socket) do
    Logger.info("Scenario loaded: #{inspect(event_data)}")

    socket =
      socket
      |> assign(:current_segment, event_data.first_segment)

    {:noreply, socket}
  end

  @impl true
  def handle_info({"decision_made", event_data}, socket) do
    Logger.info("Decision made: #{inspect(event_data)}")

    # Update current segment
    next_segment =
      get_segment_by_index(
        socket.assigns.scenario_state.video_segments,
        event_data.next_segment_index
      )

    socket =
      socket
      |> assign(:current_segment, next_segment)
      |> assign(:performance_metrics, event_data.performance_update)

    {:noreply, socket}
  end

  @impl true
  def handle_info({"decision_timeout", event_data}, socket) do
    Logger.info("Decision timeout: #{inspect(event_data)}")

    socket =
      socket
      |> assign(:show_decision_overlay, false)
      |> assign(:decision_timer_active, false)

    {:noreply, socket}
  end

  @impl true
  def handle_info({"scenario_completed", event_data}, socket) do
    Logger.info("Scenario completed: #{inspect(event_data)}")

    socket =
      socket
      |> assign(:scenario_completed, true)
      |> assign(:final_assessment, event_data.assessment)

    {:noreply, socket}
  end

  # Render functions

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white">
      <!-- Header -->
      <div class="bg-gray-900 border-b border-gray-800 p-4">
        <div class="max-w-7xl mx-auto flex justify-between items-center">
          <div>
            <h1 class="text-2xl font-bold">Crisis Video Scenario</h1>
            <p class="text-gray-400">Interactive training simulation</p>
          </div>
          <div class="flex items-center space-x-4">
            <!-- Performance Indicator -->
            <div class="bg-gray-800 rounded-lg p-3">
              <div class="text-sm text-gray-400">Overall Score</div>
              <div class="text-xl font-bold text-green-400">
                {round(@performance_metrics.effectiveness_score * 100)}%
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto p-6">
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
          
    <!-- Video Player Section -->
          <div class="lg:col-span-3">
            <div class="bg-gray-900 rounded-lg overflow-hidden relative">
              
    <!-- Video Element -->
              <div
                id="crisis-video-player"
                phx-hook="CrisisVideoPlayer"
                data-user-id={@user_id}
                data-scenario-id={@scenario_id}
                class="relative"
              >
                <video
                  id="scenario-video"
                  class="w-full h-auto"
                  controls
                  phx-update="ignore"
                >
                  <source src={@current_segment.video_url} type="video/mp4" /> Your browser does not support the video tag.
                </video>
                
    <!-- Decision Overlay -->
                <div
                  :if={@show_decision_overlay}
                  class="absolute inset-0 bg-black/75 flex items-center justify-center z-10"
                >
                  <div class="bg-gray-900 p-8 rounded-lg max-w-3xl w-full mx-4 border border-gray-700">
                    <h3 class="text-2xl font-bold text-white mb-4">Decision Point</h3>
                    <p class="text-gray-300 mb-6">How do you proceed?</p>
                    
    <!-- Decision Options -->
                    <div class="space-y-4">
                      <div :for={option <- @decision_options} class="decision-option">
                        <button
                          phx-click="make_decision"
                          phx-value-option={option.id}
                          phx-value-confidence="0.8"
                          class="w-full text-left p-4 rounded-lg border border-gray-600
                                       hover:border-blue-500 hover:bg-gray-800 transition-colors"
                        >
                          <div class="flex justify-between items-start mb-2">
                            <span class="text-white font-medium">{option.text}</span>
                            <span class={"px-2 py-1 rounded text-xs #{risk_color(option.risk_level)}"}>
                              {String.upcase(to_string(option.risk_level))}
                            </span>
                          </div>
                          <div class="text-gray-400 text-sm">
                            Expected: {option.expected_outcome}
                          </div>
                          <div class="mt-2 flex items-center space-x-2">
                            <span class="text-xs text-gray-500">Effectiveness:</span>
                            <div class="flex-1 bg-gray-700 rounded-full h-1">
                              <div
                                class="bg-blue-500 h-1 rounded-full"
                                style={"width: #{option.effectiveness_score * 100}%"}
                              >
                              </div>
                            </div>
                            <span class="text-xs text-gray-400">{round(option.effectiveness_score * 100)}%</span>
                          </div>
                        </button>
                      </div>
                    </div>
                    
    <!-- Time Limit Progress Bar -->
                    <div :if={@decision_timer_active} class="mt-6">
                      <div class="flex justify-between items-center mb-2">
                        <span class="text-gray-400 text-sm">Time Remaining</span>
                        <span class="text-white font-mono">{@time_remaining}s</span>
                      </div>
                      <div class="w-full bg-gray-700 rounded-full h-3">
                        <div
                          class="bg-gradient-to-r from-green-500 via-yellow-500 to-red-500 h-3 rounded-full transition-all duration-1000"
                          style={"width: #{@time_remaining}%"}
                        >
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
              
    <!-- Video Controls -->
              <div class="p-4 bg-gray-800">
                <div class="flex justify-between items-center">
                  <div class="text-sm text-gray-400">
                    Segment {(@scenario_state.current_segment || 0) + 1} of {length(@scenario_state.video_segments || [])}
                  </div>
                  <div class="flex space-x-2">
                    <button
                      phx-click="restart_scenario"
                      class="px-4 py-2 bg-gray-700 hover:bg-gray-600 rounded text-sm"
                    >
                      Restart
                    </button>
                    <button
                      :if={@scenario_completed}
                      phx-click="show_assessment"
                      class="px-4 py-2 bg-blue-600 hover:bg-blue-700 rounded text-sm"
                    >
                      View Assessment
                    </button>
                  </div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Sidebar -->
          <div class="space-y-6">
            
    <!-- Performance Dashboard -->
            <div class="bg-gray-900 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-white mb-4">Performance</h3>

              <div class="space-y-4">
                <div :for={{metric, value} <- performance_metrics_list(@performance_metrics)}>
                  <div class="flex justify-between items-center mb-1">
                    <span class="text-gray-300 text-sm">{metric}</span>
                    <span class="text-white font-medium">{round(value * 100)}%</span>
                  </div>
                  <div class="w-full bg-gray-700 rounded-full h-2">
                    <div
                      class={"h-2 rounded-full transition-all duration-500 #{metric_color(value)}"}
                      style={"width: #{value * 100}%"}
                    >
                    </div>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Coaching Messages -->
            <div :if={@coaching_messages != []} class="bg-gray-900 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-white mb-4">Live Coaching</h3>

              <div class="space-y-3">
                <div
                  :for={message <- @coaching_messages}
                  class={"p-3 rounded border-l-4 #{coaching_color(message.priority)} bg-gray-800"}
                >
                  <div class="font-medium text-white text-sm">{message.category}</div>
                  <div class="text-gray-300 text-xs">{message.message}</div>
                </div>
              </div>
            </div>
            
    <!-- Scenario Info -->
            <div class="bg-gray-900 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-white mb-4">Scenario Info</h3>

              <div class="space-y-3 text-sm">
                <div>
                  <span class="text-gray-400">Current Segment:</span>
                  <span class="text-white ml-2">{@current_segment.id}</span>
                </div>
                <div>
                  <span class="text-gray-400">Decisions Made:</span>
                  <span class="text-white ml-2">{length(@scenario_state.decision_history || [])}</span>
                </div>
                <div>
                  <span class="text-gray-400">Time Elapsed:</span>
                  <span class="text-white ml-2">{format_duration(@scenario_state.total_time_elapsed || 0)}</span>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Final Assessment Modal -->
      <div
        :if={@scenario_completed}
        class="fixed inset-0 bg-black/75 flex items-center justify-center z-50"
      >
        <div class="bg-gray-900 rounded-lg p-8 max-w-4xl w-full mx-4 max-h-[80vh] overflow-y-auto">
          <h2 class="text-2xl font-bold text-white mb-6">Scenario Assessment</h2>
          
    <!-- Performance Summary -->
          <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
            <div class="text-center">
              <div class="text-3xl font-bold text-green-400">
                {round(@final_assessment.overall_score * 100)}%
              </div>
              <div class="text-gray-400">Overall Score</div>
            </div>
            <div class="text-center">
              <div class="text-3xl font-bold text-blue-400">
                {@final_assessment.total_decisions}
              </div>
              <div class="text-gray-400">Decisions Made</div>
            </div>
            <div class="text-center">
              <div class="text-3xl font-bold text-purple-400">
                {format_duration(@final_assessment.total_time)}
              </div>
              <div class="text-gray-400">Total Time</div>
            </div>
          </div>
          
    <!-- Coaching Recommendations -->
          <div :if={@final_assessment.coaching_recommendations != []} class="mb-8">
            <h3 class="text-lg font-semibold text-white mb-4">Coaching Recommendations</h3>
            <div class="space-y-3">
              <div
                :for={rec <- @final_assessment.coaching_recommendations}
                class={"p-4 rounded border border-gray-700 bg-gray-800 border-l-4 #{coaching_color(rec.priority)}"}
              >
                <div class="font-medium text-white">{rec.category}</div>
                <div class="text-gray-300 text-sm mt-1">{rec.message}</div>
                <ul class="text-gray-400 text-xs mt-2 space-y-1">
                  <li :for={action <- rec.actions}>• {action}</li>
                </ul>
              </div>
            </div>
          </div>
          
    <!-- Action Buttons -->
          <div class="flex justify-end space-x-4">
            <button
              phx-click="restart_scenario"
              class="px-6 py-2 bg-gray-700 hover:bg-gray-600 rounded"
            >
              Try Again
            </button>
            <button class="px-6 py-2 bg-blue-600 hover:bg-blue-700 rounded">
              Continue Training
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp ensure_engine_started(user_id) do
    case Registry.lookup(CrisisTraining.VideoRegistry, user_id) do
      [] ->
        # Start the engine
        {:ok, _pid} = CrisisTraining.VideoScenarioEngine.start_link(user_id)

      [{_pid, _}] ->
        # Engine already running
        :ok
    end
  end

  defp get_current_segment_info(user_id) do
    case CrisisTraining.VideoScenarioEngine.get_current_segment(user_id) do
      segment when is_map(segment) -> segment
      _ -> %{id: "unknown", video_url: "", duration: 0}
    end
  end

  defp should_trigger_decision_point?(segment, current_time_ms) do
    case segment do
      %{decision_point: %{timestamp: timestamp}} when current_time_ms >= timestamp ->
        true

      _ ->
        false
    end
  end

  defp show_decision_overlay(socket) do
    segment = socket.assigns.current_segment

    socket
    |> assign(:show_decision_overlay, true)
    |> assign(:decision_options, segment.decision_point.options)
    |> assign(:time_remaining, segment.decision_point.time_limit)
  end

  defp start_decision_timer(socket) do
    # This would typically use a JavaScript timer
    # For now, we'll just mark it as active
    assign(socket, :decision_timer_active, true)
  end

  defp get_segment_by_index(segments, index) do
    Enum.at(segments, index) || %{id: "unknown", video_url: "", duration: 0}
  end

  defp maybe_add_coaching_message(socket, metrics) do
    new_message =
      cond do
        metrics.decision_quality < 0.5 ->
          %{
            category: "Decision Quality",
            priority: :high,
            message: "Consider taking more time to evaluate your options"
          }

        metrics.stress_management < 0.4 ->
          %{
            category: "Stress Management",
            priority: :medium,
            message: "Focus on staying calm under pressure"
          }

        true ->
          nil
      end

    case new_message do
      nil -> socket
      message -> assign(socket, :coaching_messages, [message | socket.assigns.coaching_messages])
    end
  end

  defp performance_metrics_list(metrics) do
    [
      {"Decision Quality", metrics.decision_quality},
      {"Stress Management", metrics.stress_management},
      {"Effectiveness", metrics.effectiveness_score}
    ]
  end

  defp risk_color(:low), do: "bg-green-600 text-green-100"
  defp risk_color(:medium), do: "bg-yellow-600 text-yellow-100"
  defp risk_color(:high), do: "bg-red-600 text-red-100"

  defp metric_color(value) when value >= 0.8, do: "bg-green-500"
  defp metric_color(value) when value >= 0.6, do: "bg-yellow-500"
  defp metric_color(value) when value >= 0.4, do: "bg-orange-500"
  defp metric_color(_), do: "bg-red-500"

  defp coaching_color(:high), do: "border-red-500"
  defp coaching_color(:medium), do: "border-yellow-500"
  defp coaching_color(:low), do: "border-blue-500"
  defp coaching_color(_), do: "border-gray-500"

  defp format_duration(seconds) when is_integer(seconds) do
    minutes = div(seconds, 60)
    remaining_seconds = rem(seconds, 60)
    "#{minutes}:#{String.pad_leading(to_string(remaining_seconds), 2, "0")}"
  end

  defp format_duration(_), do: "0:00"
end
