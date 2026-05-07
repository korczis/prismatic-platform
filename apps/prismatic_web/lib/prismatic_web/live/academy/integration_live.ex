# OTEL:NO_LOGGING_OK - Pre-existing gap, change was moduledoc or atom fix only
# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.Academy.IntegrationLive do
  @moduledoc """
  Academy-DD Integration Dashboard

  Displays unified progress tracking, cross-system correlations,
  and integrated learning-investigation workflows.
  """

  use PrismaticWeb, :live_view

  alias PrismaticAcademy.DdIntegration
  alias PrismaticAcademy.UnifiedProgressTracker
  alias PrismaticDd.AcademyIntegration

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "academy:integration")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:pipeline")
    end

    socket =
      socket
      |> assign(:page_title, "Academy-DD Integration")
      |> assign(:user_id, get_current_user_id(socket))
      |> assign(:view_mode, :overview)
      |> assign(:selected_topic, nil)
      |> assign(:selected_case, nil)
      |> assign(:loading_states, %{})
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    view_mode =
      case Map.get(params, "view", "overview") do
        "overview" -> :overview
        "topics" -> :topics
        "cases" -> :cases
        "evidence" -> :evidence
        "integration" -> :integration
        _ -> :overview
      end

    socket =
      socket
      |> assign(:view_mode, view_mode)
      |> maybe_load_specific_view(view_mode, params)

    {:noreply, socket}
  end

  @impl true
  def handle_event("change_view", %{"view" => view}, socket) do
    path = ~p"/hub/academy/integration?view=#{view}"
    {:noreply, push_patch(socket, to: path)}
  end

  def handle_event("select_topic", %{"topic_slug" => topic_slug}, socket) do
    socket =
      socket
      |> assign(:selected_topic, topic_slug)
      |> assign(:loading_states, Map.put(socket.assigns.loading_states, :topic_cases, true))
      |> load_topic_cases(topic_slug)

    {:noreply, socket}
  end

  def handle_event("select_case", %{"case_id" => case_id}, socket) do
    socket =
      socket
      |> assign(:selected_case, case_id)
      |> assign(:loading_states, Map.put(socket.assigns.loading_states, :case_recommendations, true))
      |> load_case_recommendations(case_id)

    {:noreply, socket}
  end

  def handle_event("start_integrated_session", %{"topic" => topic_slug, "case" => case_id}, socket) do
    user_id = socket.assigns.user_id

    case DdIntegration.start_integrated_session(user_id, topic_slug, case_id) do
      {:ok, session} ->
        socket =
          socket
          |> put_flash(:info, "Integrated learning-investigation session started!")
          |> assign(:active_session, session)

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start session: #{reason}")}
    end
  end

  def handle_event("record_cross_evidence", %{"evidence" => evidence_params}, socket) do
    case socket.assigns[:active_session] do
      %{integration_session_id: session_id} ->
        evidence = %{
          type: evidence_params["type"],
          confidence: String.to_float(evidence_params["confidence"]),
          findings: Jason.decode!(evidence_params["findings"] || "{}")
        }

        source =
          case evidence_params["source"] do
            "academy" -> :academy
            "dd" -> :dd
            "labs" -> :labs
            "glossary" -> :glossary
            "investigation" -> :investigation
            other when is_binary(other) -> String.to_existing_atom(other)
          end

        case DdIntegration.record_cross_system_evidence(session_id, evidence, source) do
          {:ok, insights} ->
            socket =
              socket
              |> put_flash(:info, "Cross-system evidence recorded!")
              |> update(:cross_evidence, fn evidence_list ->
                [%{evidence: evidence, insights: insights, recorded_at: DateTime.utc_now()} | evidence_list || []]
              end)

            {:noreply, socket}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to record evidence: #{reason}")}
        end

      _ ->
        {:noreply, put_flash(socket, :error, "No active integrated session")}
    end
  end

  def handle_event("refresh_progress", _params, socket) do
    socket = load_unified_progress(socket)
    {:noreply, socket}
  end

  def handle_event("get_recommendations", _params, socket) do
    socket = load_adaptive_recommendations(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:integration_update, update}, socket) do
    # Handle real-time integration updates
    socket =
      case update.type do
        :cross_evidence_recorded ->
          update(:cross_evidence, socket, &[update.data | &1 || []])

        :correlation_updated ->
          assign(socket, :live_correlation, update.data)

        :session_completed ->
          put_flash(socket, :info, "Integration session completed!")

        _ ->
          socket
      end

    {:noreply, socket}
  end

  ## Template Rendering

  @impl true
  def render(assigns) do
    ~H"""
    <.page_chrome
      title="Academy-DD Integration"
      subtitle="Unified learning and investigation workflows"
      breadcrumbs={[
        %{label: "Dashboard", href: "/hub/dashboard"},
        %{label: "Academy", href: "/hub/academy"},
        %{label: "Integration"}
      ]}
    >
      <div class="academy-integration-dashboard">
        <!-- Header with Navigation -->
        <div class="bg-gray-900 text-white px-6 py-4 mb-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold">Academy-DD Integration</h1>
              <p class="text-gray-300 mt-1">
                Unified learning and investigation workflows
              </p>
            </div>
            <div class="flex space-x-4">
              <.button
                phx-click="change_view"
                phx-value-view="overview"
                class={"px-4 py-2 rounded #{if @view_mode == :overview, do: "bg-blue-600", else: "bg-gray-600"}"}
              >
                Overview
              </.button>
              <.button
                phx-click="change_view"
                phx-value-view="correlations"
                class={"px-4 py-2 rounded #{if @view_mode == :correlations, do: "bg-blue-600", else: "bg-gray-600"}"}
              >
                Correlations
              </.button>
              <.button
                phx-click="change_view"
                phx-value-view="sessions"
                class={"px-4 py-2 rounded #{if @view_mode == :sessions, do: "bg-blue-600", else: "bg-gray-600"}"}
              >
                Sessions
              </.button>
            </div>
          </div>
        </div>
        
    <!-- Main Content based on view mode -->
        <div class="px-6 pb-6">
          <%= case @view_mode do %>
            <% :overview -> %>
              <.render_overview assigns={assigns} />
            <% :correlations -> %>
              <.render_correlations assigns={assigns} />
            <% :sessions -> %>
              <.render_sessions assigns={assigns} />
            <% _ -> %>
              <div class="text-center text-gray-500 py-12">
                <p>Invalid view mode</p>
              </div>
          <% end %>
        </div>
      </div>
    </.page_chrome>
    """
  end

  ## View Components

  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Unified Progress Card -->
      <div class="lg:col-span-2 bg-white rounded-lg shadow-md p-6">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-lg font-semibold text-gray-900">Unified Progress</h2>
          <.button phx-click="refresh_progress" class="text-sm bg-blue-500 text-white px-3 py-1 rounded">
            Refresh
          </.button>
        </div>

        <%= if Map.get(assigns, :unified_progress) do %>
          <div class="space-y-4">
            <!-- Integration Score -->
            <div class="bg-blue-50 p-4 rounded-lg">
              <div class="flex items-center justify-between">
                <span class="text-blue-900 font-medium">Integration Score</span>
                <span class="text-2xl font-bold text-blue-600">
                  {Float.round(@unified_progress.integration_score * 100, 1)}%
                </span>
              </div>
              <div class="mt-2 bg-blue-200 rounded-full h-2">
                <div class="bg-blue-600 h-2 rounded-full" style={"width: #{@unified_progress.integration_score * 100}%"}>
                </div>
              </div>
            </div>
            
    <!-- Academy + DD Progress -->
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div class="bg-green-50 p-4 rounded-lg">
                <h3 class="text-green-900 font-medium mb-2">Academy Progress</h3>
                <div class="space-y-1 text-sm">
                  <div class="flex justify-between">
                    <span>Completed Topics:</span>
                    <span class="font-semibold">{@unified_progress.academy_progress.completed_topics}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>In Progress:</span>
                    <span class="font-semibold">{@unified_progress.academy_progress.in_progress_topics}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>Total Evidence:</span>
                    <span class="font-semibold">{@unified_progress.academy_progress.total_evidence}</span>
                  </div>
                </div>
              </div>

              <div class="bg-purple-50 p-4 rounded-lg">
                <h3 class="text-purple-900 font-medium mb-2">DD Progress</h3>
                <div class="space-y-1 text-sm">
                  <div class="flex justify-between">
                    <span>Total Cases:</span>
                    <span class="font-semibold">{@unified_progress.dd_progress.total_cases}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>Completed:</span>
                    <span class="font-semibold">{@unified_progress.dd_progress.completed_cases}</span>
                  </div>
                  <div class="flex justify-between">
                    <span>Active:</span>
                    <span class="font-semibold">{@unified_progress.dd_progress.active_investigations}</span>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Performance Metrics -->
            <div class="bg-gray-50 p-4 rounded-lg">
              <h3 class="text-gray-900 font-medium mb-2">Performance Metrics</h3>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
                <div class="flex justify-between">
                  <span>Learning Velocity:</span>
                  <span class="font-semibold">{Float.round(@unified_progress.learning_velocity, 2)} topics/hour</span>
                </div>
                <div class="flex justify-between">
                  <span>Investigation Efficiency:</span>
                  <span class="font-semibold">{Float.round(@unified_progress.investigation_efficiency, 2)}</span>
                </div>
              </div>
            </div>
          </div>
        <% else %>
          <div class="text-center text-gray-500 py-8">
            <p>Loading unified progress...</p>
          </div>
        <% end %>
      </div>
      
    <!-- Topic-Case Mapping -->
      <div class="bg-white rounded-lg shadow-md p-6">
        <h2 class="text-lg font-semibold text-gray-900 mb-4">Topic-Case Mapping</h2>
        
    <!-- Academy Topics -->
        <div class="mb-6">
          <h3 class="text-sm font-medium text-gray-700 mb-2">Academy Topics</h3>
          <%= if Map.get(assigns, :academy_topics) do %>
            <div class="space-y-2">
              <%= for topic <- @academy_topics do %>
                <div
                  class="p-2 bg-blue-50 rounded cursor-pointer hover:bg-blue-100"
                  phx-click="select_topic"
                  phx-value-topic_slug={topic.slug}
                >
                  <div class="text-sm font-medium text-blue-900">{topic.title}</div>
                  <div class="text-xs text-blue-700">
                    {topic.category} | {topic.difficulty} | {topic.estimated_duration}min
                  </div>
                </div>
              <% end %>
            </div>
          <% else %>
            <p class="text-gray-500 text-sm">Loading topics...</p>
          <% end %>
        </div>
        
    <!-- Related DD Cases -->
        <%= if Map.get(assigns, :topic_cases) do %>
          <div>
            <h3 class="text-sm font-medium text-gray-700 mb-2">Related DD Cases</h3>
            <div class="space-y-2">
              <%= for case_data <- @topic_cases do %>
                <div
                  class="p-2 bg-purple-50 rounded cursor-pointer hover:bg-purple-100"
                  phx-click="select_case"
                  phx-value-case_id={case_data.id}
                >
                  <div class="text-sm font-medium text-purple-900">{case_data.title}</div>
                  <div class="text-xs text-purple-700">
                    Relevance: {Float.round(case_data.relevance_score * 100, 1)}% |
                    Learning Value: {Float.round(case_data.learning_value * 100, 1)}%
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>

    <!-- Adaptive Recommendations -->
    <%= if Map.get(assigns, :adaptive_recommendations) do %>
      <div class="mt-6 bg-white rounded-lg shadow-md p-6">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-lg font-semibold text-gray-900">Adaptive Recommendations</h2>
          <.button phx-click="get_recommendations" class="text-sm bg-green-500 text-white px-3 py-1 rounded">
            Refresh
          </.button>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <%= for rec <- @adaptive_recommendations do %>
            <div class="border rounded-lg p-4 hover:border-blue-500 transition-colors">
              <div class="flex items-start justify-between mb-2">
                <h3 class="font-medium text-gray-900">{rec.title}</h3>
                <span class={[
                  "px-2 py-1 text-xs rounded",
                  case rec.priority do
                    :high -> "bg-red-500/10 text-red-300"
                    :medium -> "bg-yellow-500/10 text-yellow-300"
                    :low -> "bg-green-500/10 text-green-300"
                  end
                ]}>
                  {rec.priority}
                </span>
              </div>

              <p class="text-sm text-gray-600 mb-3">{rec.description}</p>

              <div class="text-xs text-gray-500 space-y-1">
                <div class="flex justify-between">
                  <span>Benefit:</span>
                  <span>{Float.round(rec.estimated_benefit * 100, 1)}%</span>
                </div>
                <div class="flex justify-between">
                  <span>Time:</span>
                  <span>{rec.time_investment}min</span>
                </div>
                <div class="flex justify-between">
                  <span>Success Probability:</span>
                  <span>{Float.round(rec.success_probability * 100, 1)}%</span>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    <% end %>

    <!-- Active Session -->
    <%= if Map.get(assigns, :active_session) do %>
      <div class="mt-6 bg-white rounded-lg shadow-md p-6">
        <h2 class="text-lg font-semibold text-gray-900 mb-4">Active Integration Session</h2>

        <div class="bg-blue-50 p-4 rounded-lg mb-4">
          <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
            <div>
              <span class="text-blue-700">Session ID:</span>
              <div class="font-mono text-xs">{@active_session.integration_session_id}</div>
            </div>
            <div>
              <span class="text-blue-700">Type:</span>
              <div class="font-semibold">{@active_session.session_type}</div>
            </div>
            <div>
              <span class="text-blue-700">Status:</span>
              <div class="font-semibold text-green-600">{@active_session.status}</div>
            </div>
            <div>
              <span class="text-blue-700">Started:</span>
              <div class="text-xs">{Calendar.strftime(@active_session.started_at, "%H:%M:%S")}</div>
            </div>
          </div>
        </div>
        
    <!-- Quick Evidence Recording -->
        <div class="border-t pt-4">
          <h3 class="font-medium text-gray-900 mb-3">Record Cross-System Evidence</h3>
          <form phx-submit="record_cross_evidence" class="space-y-3">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <input
                type="text"
                name="evidence[type]"
                placeholder="Evidence type"
                class="border rounded px-3 py-2 text-sm"
                required
              />
              <select name="evidence[source]" class="border rounded px-3 py-2 text-sm" required>
                <option value="">Select source</option>
                <option value="academy">Academy</option>
                <option value="dd">DD Investigation</option>
              </select>
            </div>
            <input
              type="number"
              name="evidence[confidence]"
              placeholder="Confidence (0.0-1.0)"
              step="0.01"
              min="0"
              max="1"
              class="border rounded px-3 py-2 text-sm w-full"
              required
            />
            <textarea
              name="evidence[findings]"
              placeholder="Findings (JSON format)"
              rows="3"
              class="border rounded px-3 py-2 text-sm w-full"
            ></textarea>
            <.button type="submit" class="bg-blue-500 text-white px-4 py-2 rounded text-sm">
              Record Evidence
            </.button>
          </form>
        </div>
      </div>
    <% end %>
    """
  end

  defp render_correlations(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow-md p-6">
      <h2 class="text-lg font-semibold text-gray-900 mb-4">Learning-Investigation Correlations</h2>
      <p class="text-gray-600">Correlation analysis view - coming soon!</p>
    </div>
    """
  end

  defp render_sessions(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow-md p-6">
      <h2 class="text-lg font-semibold text-gray-900 mb-4">Integration Sessions</h2>
      <p class="text-gray-600">Session management view - coming soon!</p>
    </div>
    """
  end

  ## Private Helper Functions

  defp load_initial_data(socket) do
    socket
    |> load_unified_progress()
    |> load_academy_topics()
    |> load_adaptive_recommendations()
  end

  defp load_unified_progress(socket) do
    user_id = socket.assigns.user_id

    case DdIntegration.get_unified_progress(user_id) do
      {:ok, progress} ->
        assign(socket, :unified_progress, progress)

      {:error, _reason} ->
        assign(socket, :unified_progress, nil)
    end
  end

  defp load_academy_topics(socket) do
    case PrismaticAcademy.TopicRegistry.list_topics() do
      {:ok, topics} ->
        # Take first 5 topics for display
        assign(socket, :academy_topics, Enum.take(topics, 5))

      {:error, _reason} ->
        assign(socket, :academy_topics, [])
    end
  end

  defp load_topic_cases(socket, topic_slug) do
    case DdIntegration.get_relevant_cases(topic_slug, limit: 3) do
      {:ok, cases} ->
        socket
        |> assign(:topic_cases, cases)
        |> assign(:loading_states, Map.put(socket.assigns.loading_states, :topic_cases, false))

      {:error, _reason} ->
        socket
        |> assign(:topic_cases, [])
        |> assign(:loading_states, Map.put(socket.assigns.loading_states, :topic_cases, false))
    end
  end

  defp load_case_recommendations(socket, case_id) do
    case AcademyIntegration.get_learning_recommendations(case_id, limit: 3) do
      {:ok, recommendations} ->
        socket
        |> assign(:case_recommendations, recommendations)
        |> assign(:loading_states, Map.put(socket.assigns.loading_states, :case_recommendations, false))

      {:error, _reason} ->
        socket
        |> assign(:case_recommendations, [])
        |> assign(:loading_states, Map.put(socket.assigns.loading_states, :case_recommendations, false))
    end
  end

  defp load_adaptive_recommendations(socket) do
    user_id = socket.assigns.user_id

    case UnifiedProgressTracker.get_adaptive_recommendations(user_id, limit: 6) do
      {:ok, recommendations} ->
        assign(socket, :adaptive_recommendations, recommendations)

      {:error, _reason} ->
        assign(socket, :adaptive_recommendations, [])
    end
  end

  defp maybe_load_specific_view(socket, _view, _params), do: socket

  defp get_current_user_id(_socket) do
    # In a real implementation, this would extract the user ID from session
    # For demo purposes, using a fixed user ID
    "demo_user_123"
  end
end
