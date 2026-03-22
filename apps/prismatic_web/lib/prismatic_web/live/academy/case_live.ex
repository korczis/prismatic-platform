# TACH:EXEMPT - Academy LiveView tested via integration suite
defmodule PrismaticWeb.Academy.CaseLive do
  @moduledoc """
  Academy Case Detail LiveView.

  Displays detailed case information with three tabs:
  - Overview: description, learning objectives, prerequisites
  - Learn: AI-generated content via AIContentGenerator
  - Evidence: Evidence tracking requirements and session status

  Route: /academy/cases/:slug
  """

  use PrismaticWeb, :live_view

  alias PrismaticAcademy.AIContentGenerator
  alias PrismaticAcademy.LearnTarget

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to Academy telemetry events for real-time chart updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "academy:evidence")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "academy:sessions")
    end

    socket =
      socket
      |> assign(:page_title, "Academy Case")
      |> assign(:case_data, nil)
      |> assign(:active_tab, :overview)
      |> assign(:session, nil)
      |> assign(:generated_content, nil)
      |> assign(:generated_examples, nil)
      |> assign(:loading, false)
      |> assign(:session_starting, false)
      |> assign(:submission_count, 0)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"slug" => slug}, _uri, socket) do
    result =
      try do
        PrismaticAcademy.get_case(slug)
      rescue
        _ -> {:error, :service_unavailable}
      catch
        :exit, _ -> {:error, :service_unavailable}
      end

    case result do
      {:ok, case_data} ->
        # Ensure case_data is a plain map (get_case may return a struct)
        case_data = if is_struct(case_data), do: Map.from_struct(case_data), else: case_data

        socket =
          socket
          |> assign(:page_title, "Case: #{Map.get(case_data, :title, slug)}")
          |> assign(:case_data, case_data)
          |> assign(:active_tab, :overview)
          |> assign(:generated_content, nil)
          |> assign(:generated_examples, nil)
          |> assign(:loading, false)

        {:noreply, socket}

      {:error, _reason} ->
        socket =
          socket
          |> put_flash(:error, "Case not found")
          |> push_navigate(to: ~p"/hub/academy/cases")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @allowed_tabs %{"overview" => :overview, "learn" => :learn, "evidence" => :evidence}

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab_atom = Map.get(@allowed_tabs, tab, :overview)
    socket = assign(socket, :active_tab, tab_atom)

    socket =
      case tab_atom do
        :learn ->
          if socket.assigns.generated_content == nil do
            send(self(), :load_ai_content)
            assign(socket, :loading, true)
          else
            socket
          end

        _ ->
          socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("start_session", _params, socket) do
    case_data = socket.assigns.case_data
    user_id = get_user_id(socket)
    socket = assign(socket, :session_starting, true)

    case PrismaticAcademy.start_case_session(user_id, case_data.slug) do
      {:ok, session_info} ->
        socket =
          socket
          |> assign(:session, session_info)
          |> assign(:session_starting, false)
          |> put_flash(:info, "Session started for #{case_data.title}")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:session_starting, false)
          |> put_flash(:error, "Failed to start session: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("simulate_evidence", _params, socket) do
    # Simulate evidence recording for chart demonstration
    if socket.assigns.session do
      confidence = :rand.uniform() * 0.8 + 0.2
      engagement = :rand.uniform(30) + 70
      {submission_count, socket} = get_submission_count(socket)

      socket =
        socket
        |> push_event("evidence_recorded", %{
          confidence: confidence,
          engagement_score: engagement,
          submission_number: submission_count
        })
        |> put_flash(:info, "Evidence recorded: #{Float.round(confidence * 100, 1)}% confidence")

      {:noreply, socket}
    else
      {:noreply, put_flash(socket, :error, "Start a session first to record evidence")}
    end
  end

  @impl true
  def handle_info(:load_ai_content, socket) do
    case_data = socket.assigns.case_data
    target = LearnTarget.new(:case, case_data.slug)
    user_level = map_difficulty_to_level(case_data.difficulty)

    socket =
      with {:ok, generated_content} <- AIContentGenerator.generate_content(target, user_level, :tutorial),
           {:ok, generated_examples} <- AIContentGenerator.generate_examples(target, user_level) do
        socket
        |> assign(:generated_content, generated_content)
        |> assign(:generated_examples, generated_examples)
        |> assign(:loading, false)
      else
        {:error, reason} ->
          require Logger

          Logger.warning("Failed to generate AI content for #{case_data.slug}: #{inspect(reason)}")

          socket
          |> assign(:loading, false)
          |> put_flash(:error, "Failed to generate learning content. Please try again.")
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:evidence_recorded, evidence_data}, socket) do
    # Real-time evidence recording event - push to chart
    socket =
      push_event(socket, "evidence_recorded", %{
        confidence: evidence_data.confidence,
        engagement_score: evidence_data.engagement_score || 75,
        submission_number: evidence_data.submission_number,
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      })

    {:noreply, socket}
  end

  @impl true
  def handle_info({:case_completed, completion_data}, socket) do
    # Case completion event - mark completion on chart
    socket =
      push_event(socket, "case_completed", %{
        final_confidence: completion_data.final_confidence,
        total_evidence: completion_data.total_evidence,
        completion_time: DateTime.to_iso8601(DateTime.utc_now())
      })

    {:noreply, socket}
  end

  @impl true
  def handle_info({:confidence_recalculated, chart_data}, socket) do
    # Batch confidence update event - update entire chart
    socket =
      push_event(socket, "confidence_updated", %{
        data: chart_data
      })

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <%= if @case_data do %>
      {PrismaticWeb.SEO.StructuredData.json_ld(
        PrismaticWeb.SEO.StructuredData.course(%{
          title: @case_data.title,
          description: @case_data.description,
          slug: @case_data.slug,
          category: to_string(@case_data.category),
          difficulty: to_string(@case_data.difficulty),
          duration: to_string(@case_data.estimated_duration)
        })
      )}
      {PrismaticWeb.SEO.StructuredData.json_ld(
        PrismaticWeb.SEO.StructuredData.breadcrumbs([
          {"Home", "/"},
          {"Academy", "/academy"},
          {"Cases", "/academy/cases"},
          {@case_data.title, "/academy/cases/#{@case_data.slug}"}
        ])
      )}
    <% end %>
    <div class="p-6 bg-gray-950 min-h-screen">
      <!-- Breadcrumbs -->
      <nav class="mb-6">
        <ol class="flex items-center space-x-2 text-sm text-gray-400">
          <li>
            <.link navigate={~p"/dashboard"} class="hover:text-blue-600 hover:text-blue-400">
              Home
            </.link>
          </li>
          <li><span class="mx-1">/</span></li>
          <li>
            <.link navigate={~p"/hub/academy/cases"} class="hover:text-blue-600 hover:text-blue-400">
              Academy
            </.link>
          </li>
          <li><span class="mx-1">/</span></li>
          <li>
            <.link navigate={~p"/hub/academy/cases"} class="hover:text-blue-600 hover:text-blue-400">
              Cases
            </.link>
          </li>
          <li><span class="mx-1">/</span></li>
          <li class="text-white font-medium">
            {case_title(@case_data)}
          </li>
        </ol>
      </nav>

      <%= if @case_data do %>
        <!-- Case Header -->
        <.case_header case_data={@case_data} session={@session} session_starting={@session_starting} />
        
    <!-- Tab Navigation -->
        <div class="border-b border-white/5 mb-6">
          <ul class="flex flex-wrap -mb-px text-sm font-medium text-center">
            <li class="mr-2">
              <button
                phx-click="switch_tab"
                phx-value-tab="overview"
                class={tab_class(:overview, @active_tab)}
              >
                Overview
              </button>
            </li>
            <li class="mr-2">
              <button
                phx-click="switch_tab"
                phx-value-tab="learn"
                class={tab_class(:learn, @active_tab)}
              >
                Learn
              </button>
            </li>
            <li class="mr-2">
              <button
                phx-click="switch_tab"
                phx-value-tab="evidence"
                class={tab_class(:evidence, @active_tab)}
              >
                Evidence
              </button>
            </li>
          </ul>
        </div>
        
    <!-- Tab Content -->
        <div class="mt-4">
          <%= case @active_tab do %>
            <% :overview -> %>
              <.overview_tab case_data={@case_data} />
            <% :learn -> %>
              <.learn_tab
                case_data={@case_data}
                generated_content={@generated_content}
                generated_examples={@generated_examples}
                loading={@loading}
              />
            <% :evidence -> %>
              <.evidence_tab case_data={@case_data} session={@session} />
          <% end %>
        </div>
      <% else %>
        <div class="text-center py-12">
          <p class="text-gray-400">Loading case data...</p>
        </div>
      <% end %>
    </div>
    """
  end

  # -- Private Components --

  defp case_header(assigns) do
    objectives_count = length(Map.get(assigns.case_data, :learning_objectives, []))
    evidence_count = length(Map.get(assigns.case_data, :evidence_types, []))

    assigns =
      assigns
      |> assign(:objectives_count, objectives_count)
      |> assign(:evidence_count, evidence_count)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6 mb-6">
      <div class="flex items-start justify-between">
        <div class="flex-1">
          <div class="flex items-center gap-3 mb-2">
            <h1 class="text-2xl font-bold text-white">
              {@case_data.title}
            </h1>
            <.difficulty_badge difficulty={@case_data.difficulty} />
          </div>
          <p class="text-gray-400 mb-4">
            {@case_data.description}
          </p>
          <div class="flex items-center gap-4 text-sm text-gray-400 flex-wrap">
            <span class="flex items-center gap-1.5">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              {@case_data.estimated_duration} min
            </span>
            <span class="flex items-center gap-1.5">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
                />
              </svg>
              Lab: {@case_data.lab_type}
            </span>
            <span class="flex items-center gap-1.5">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"
                />
              </svg>
              {@objectives_count} objectives
            </span>
            <span class="flex items-center gap-1.5">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              {@evidence_count} evidence types
            </span>
          </div>
          <div class="mt-3 flex items-center gap-2 flex-wrap">
            <%= for tag <- Map.get(@case_data, :tags, []) do %>
              <span class="px-2.5 py-1 bg-blue-50 bg-blue-500/30 text-blue-300 rounded-lg text-xs font-medium border border-blue-500/20">
                {tag}
              </span>
            <% end %>
          </div>
        </div>
        <div class="ml-4 flex-shrink-0">
          <%= if @session do %>
            <div class="text-center p-3 bg-green-50 bg-green-500/20 rounded-lg border border-green-500/20">
              <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-green-500/10 text-green-300">
                Session Active
              </span>
              <p class="text-xs text-gray-400 mt-2">
                {format_session_id(@session.session_id)}
              </p>
            </div>
          <% else %>
            <div class="flex flex-col gap-2">
              <button
                phx-click="start_session"
                disabled={@session_starting}
                class="px-5 py-2.5 bg-blue-600 text-white rounded-lg hover:bg-blue-700 focus:ring-4 focus:ring-blue-500/30 disabled:opacity-50 disabled:cursor-not-allowed font-medium text-sm inline-flex items-center gap-2"
              >
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                  />
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                <%= if @session_starting do %>
                  Starting...
                <% else %>
                  Start Session
                <% end %>
              </button>
              <.link
                navigate={~p"/hub/academy/cases/#{@case_data.slug}/lab"}
                class="px-5 py-2.5 bg-green-600 text-white rounded-lg hover:bg-green-700 focus:ring-4 focus:ring-green-500/30 font-medium text-sm inline-flex items-center justify-center gap-2"
              >
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19.428 15.428a2 2 0 00-1.022-.547l-2.387-.477a6 6 0 00-3.86.517l-.318.158a6 6 0 01-3.86.517L6.05 15.21a2 2 0 00-1.806.547M8 4h8l-1 1v5.172a2 2 0 00.586 1.414l5 5c1.26 1.26.367 3.414-1.415 3.414H4.828c-1.782 0-2.674-2.154-1.414-3.414l5-5A2 2 0 009 10.172V5L8 4z"
                  />
                </svg>
                Open Interactive Lab
              </.link>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp overview_tab(assigns) do
    objectives = Map.get(assigns.case_data, :learning_objectives, [])
    prerequisites = Map.get(assigns.case_data, :prerequisites, [])
    evidence_types = Map.get(assigns.case_data, :evidence_types, [])
    success_criteria = Map.get(assigns.case_data, :success_criteria, %{})

    assigns =
      assigns
      |> assign(:objectives, objectives)
      |> assign(:prerequisites, prerequisites)
      |> assign(:evidence_types, evidence_types)
      |> assign(:success_criteria, success_criteria)

    ~H"""
    <!-- Quick Stats Cards -->
    <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
      <div class="bg-white/[0.03] rounded-lg shadow p-4 border border-white/5">
        <div class="flex items-center gap-3">
          <div class="flex-shrink-0 w-10 h-10 flex items-center justify-center rounded-lg bg-blue-500/50">
            <svg class="w-5 h-5 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          </div>
          <div>
            <div class="text-xl font-bold text-white">{@case_data.estimated_duration}</div>
            <div class="text-xs text-gray-400">Minutes</div>
          </div>
        </div>
      </div>
      <div class="bg-white/[0.03] rounded-lg shadow p-4 border border-white/5">
        <div class="flex items-center gap-3">
          <div class="flex-shrink-0 w-10 h-10 flex items-center justify-center rounded-lg bg-green-500/50">
            <svg class="w-5 h-5 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"
              />
            </svg>
          </div>
          <div>
            <div class="text-xl font-bold text-white">{length(@objectives)}</div>
            <div class="text-xs text-gray-400">Objectives</div>
          </div>
        </div>
      </div>
      <div class="bg-white/[0.03] rounded-lg shadow p-4 border border-white/5">
        <div class="flex items-center gap-3">
          <div class="flex-shrink-0 w-10 h-10 flex items-center justify-center rounded-lg bg-purple-500/50">
            <svg class="w-5 h-5 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
          </div>
          <div>
            <div class="text-xl font-bold text-white">{length(@evidence_types)}</div>
            <div class="text-xs text-gray-400">Evidence Types</div>
          </div>
        </div>
      </div>
      <div class="bg-white/[0.03] rounded-lg shadow p-4 border border-white/5">
        <div class="flex items-center gap-3">
          <div class="flex-shrink-0 w-10 h-10 flex items-center justify-center rounded-lg bg-yellow-500/50">
            <svg class="w-5 h-5 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
            </svg>
          </div>
          <div>
            <div class="text-xl font-bold text-white">{map_size(@success_criteria)}</div>
            <div class="text-xs text-gray-400">Success Criteria</div>
          </div>
        </div>
      </div>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Main Content -->
      <div class="lg:col-span-2 space-y-6">
        <!-- Narrative -->
        <div class="bg-white/[0.03] rounded-lg shadow p-6 border border-white/5">
          <h2 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
            <svg class="w-5 h-5 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
              />
            </svg>
            Case Narrative
          </h2>
          <div class="prose prose-sm prose-invert max-w-none prose-p:text-gray-300 prose-headings:text-white prose-a:text-blue-400">
            <pre class="whitespace-pre-wrap text-gray-300 font-sans text-sm leading-relaxed"><%= Map.get(@case_data, :narrative, @case_data.description) %></pre>
          </div>
        </div>
        
    <!-- Learning Objectives (Full) -->
        <div class="bg-white/[0.03] rounded-lg shadow p-6 border border-white/5">
          <h2 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
            <svg class="w-5 h-5 text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"
              />
            </svg>
            Learning Objectives
          </h2>
          <div class="space-y-3">
            <%= for {objective, idx} <- Enum.with_index(@objectives) do %>
              <div class="flex items-start gap-3 p-3 bg-green-50 bg-green-500/10 rounded-lg border border-green-100 border-green-900/30">
                <div class="flex-shrink-0 w-6 h-6 flex items-center justify-center rounded-full bg-green-500/50 text-green-400 text-xs font-bold">
                  {idx + 1}
                </div>
                <span class="text-sm text-gray-300">{objective}</span>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Evidence Types Required -->
        <%= if length(@evidence_types) > 0 do %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6 border border-white/5">
            <h2 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
              <svg class="w-5 h-5 text-purple-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              Required Evidence
            </h2>
            <div class="grid grid-cols-1 lg:grid-cols-2 gap-3">
              <%= for evidence_type <- @evidence_types do %>
                <div class="flex items-center gap-3 p-3 bg-purple-50 bg-purple-500/10 rounded-lg border border-purple-100 border-purple-900/30">
                  <div class="flex-shrink-0 w-8 h-8 flex items-center justify-center rounded-full bg-purple-500/50">
                    <svg
                      class="w-4 h-4 text-purple-400"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                      />
                    </svg>
                  </div>
                  <div>
                    <span class="text-sm font-medium text-white">
                      {format_evidence_type(evidence_type)}
                    </span>
                    <span class="block text-xs text-gray-400">
                      Not collected yet
                    </span>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Sidebar -->
      <div class="space-y-6">
        <!-- Case Details Card -->
        <div class="bg-white/[0.03] rounded-lg shadow p-6 border border-white/5">
          <h3 class="text-sm font-semibold text-white mb-4">Case Details</h3>
          <dl class="space-y-3">
            <div class="flex items-center justify-between">
              <dt class="text-xs text-gray-400">Difficulty</dt>
              <dd><.difficulty_badge difficulty={@case_data.difficulty} /></dd>
            </div>
            <div class="flex items-center justify-between">
              <dt class="text-xs text-gray-400">Duration</dt>
              <dd class="text-sm font-medium text-white">{@case_data.estimated_duration} min</dd>
            </div>
            <div class="flex items-center justify-between">
              <dt class="text-xs text-gray-400">Lab Type</dt>
              <dd>
                <span class="px-2 py-0.5 text-xs font-medium bg-blue-500/10 text-blue-300 rounded">
                  {@case_data.lab_type}
                </span>
              </dd>
            </div>
            <div class="flex items-center justify-between">
              <dt class="text-xs text-gray-400">Slug</dt>
              <dd class="text-xs font-mono text-gray-300">{@case_data.slug}</dd>
            </div>
          </dl>
        </div>
        
    <!-- Prerequisites -->
        <div class="bg-white/[0.03] rounded-lg shadow p-6 border border-white/5">
          <h3 class="text-sm font-semibold text-white mb-3 flex items-center gap-2">
            <svg class="w-4 h-4 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
            Prerequisites
          </h3>
          <%= if @prerequisites == [] do %>
            <div class="p-3 bg-green-50 bg-green-500/10 rounded-lg border border-green-100 border-green-900/30">
              <p class="text-sm text-green-700 text-green-400 flex items-center gap-2">
                <svg class="w-4 h-4 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
                No prerequisites - open to all
              </p>
            </div>
          <% else %>
            <ul class="space-y-2">
              <%= for prereq <- @prerequisites do %>
                <li class="flex items-center gap-2 p-2 bg-gray-950 rounded-lg">
                  <svg class="w-4 h-4 text-blue-500 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  <span class="text-sm text-gray-300">{prereq}</span>
                </li>
              <% end %>
            </ul>
          <% end %>
        </div>
        
    <!-- Success Criteria -->
        <%= if map_size(@success_criteria) > 0 do %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6 border border-white/5">
            <h3 class="text-sm font-semibold text-white mb-3 flex items-center gap-2">
              <svg class="w-4 h-4 text-yellow-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12l2 2 4-4M7.835 4.697a3.42 3.42 0 001.946-.806 3.42 3.42 0 014.438 0 3.42 3.42 0 001.946.806 3.42 3.42 0 013.138 3.138 3.42 3.42 0 00.806 1.946 3.42 3.42 0 010 4.438 3.42 3.42 0 00-.806 1.946 3.42 3.42 0 01-3.138 3.138 3.42 3.42 0 00-1.946.806 3.42 3.42 0 01-4.438 0 3.42 3.42 0 00-1.946-.806 3.42 3.42 0 01-3.138-3.138 3.42 3.42 0 00-.806-1.946 3.42 3.42 0 010-4.438 3.42 3.42 0 00.806-1.946 3.42 3.42 0 013.138-3.138z"
                />
              </svg>
              Success Criteria
            </h3>
            <div class="space-y-2">
              <%= for {key, value} <- @success_criteria do %>
                <div class="flex items-center justify-between p-2 bg-gray-950 rounded-lg text-sm">
                  <span class="text-gray-400">{format_criteria_key(key)}</span>
                  <span class={"font-medium " <> if(format_criteria_value(value) == "Required", do: "text-green-400", else: "text-white")}>
                    {format_criteria_value(value)}
                  </span>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Tags -->
        <div class="bg-white/[0.03] rounded-lg shadow p-6 border border-white/5">
          <h3 class="text-sm font-semibold text-white mb-3">Tags</h3>
          <div class="flex flex-wrap gap-2">
            <%= for tag <- Map.get(@case_data, :tags, []) do %>
              <span class="px-2.5 py-1 bg-blue-50 bg-blue-500/30 text-blue-300 rounded-lg text-xs font-medium border border-blue-500/20">
                {tag}
              </span>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp learn_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <%= if @loading do %>
        <div class="bg-white/[0.03] rounded-lg shadow p-12 text-center">
          <div class="inline-block animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600 mb-4"></div>
          <p class="text-gray-400">Generating learning content...</p>
        </div>
      <% else %>
        <!-- Generated Tutorial Content -->
        <%= if @generated_content do %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <div class="flex items-center justify-between mb-4">
              <h2 class="text-lg font-semibold text-white">
                {@generated_content.title}
              </h2>
              <div class="flex items-center gap-2 text-xs text-gray-400">
                <span>{@generated_content.metadata.word_count} words</span>
                <span>|</span>
                <span>{@generated_content.metadata.section_count} sections</span>
                <span>|</span>
                <span>Level: {format_level(@generated_content.metadata.user_level)}</span>
                <%= if @generated_content.metadata.cache_hit do %>
                  <span class="px-1.5 py-0.5 bg-yellow-500/10 text-yellow-300 rounded text-xs">
                    cached
                  </span>
                <% end %>
              </div>
            </div>
            <div class="prose prose-sm prose-invert max-w-none prose-p:text-gray-300 prose-headings:text-white prose-a:text-blue-400">
              <pre class="whitespace-pre-wrap text-gray-300 font-sans text-sm leading-relaxed">{@generated_content.content}</pre>
            </div>
          </div>
        <% else %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6 text-center">
            <p class="text-gray-400">
              Content generation unavailable. Please try again later.
            </p>
          </div>
        <% end %>
        
    <!-- Generated Examples -->
        <%= if @generated_examples && @generated_examples.total_examples > 0 do %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h2 class="text-lg font-semibold text-white mb-4">
              Examples
              <span class="text-sm font-normal text-gray-400 ml-2">
                ({@generated_examples.total_examples} examples at {format_level(@generated_examples.complexity_level)} level)
              </span>
            </h2>
            <div class="space-y-4">
              <%= for example <- @generated_examples.examples do %>
                <div class="border border-white/5 rounded-lg p-4">
                  <h3 class="text-sm font-semibold text-white mb-2">
                    {Map.get(example, :title, "Example")}
                  </h3>
                  <%= if Map.get(example, :code) do %>
                    <pre class="bg-gray-900 text-gray-100 rounded p-3 text-xs overflow-x-auto mb-2"><code>{Map.get(example, :code, "")}</code></pre>
                  <% end %>
                  <%= if Map.get(example, :explanation) do %>
                    <p class="text-sm text-gray-400">
                      {Map.get(example, :explanation, "")}
                    </p>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end

  defp evidence_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Evidence Types Required -->
      <div class="bg-white/[0.03] rounded-lg shadow p-6">
        <h2 class="text-lg font-semibold text-white mb-4">
          Required Evidence Types
        </h2>
        <p class="text-sm text-gray-400 mb-4">
          Complete this case by collecting the following evidence types during your session.
        </p>
        <ul class="space-y-3">
          <%= for evidence_type <- Map.get(@case_data, :evidence_types, []) do %>
            <li class="flex items-center gap-3 p-3 bg-white/[0.03] rounded-lg">
              <div class="flex-shrink-0 w-8 h-8 flex items-center justify-center rounded-full bg-blue-500/10">
                <svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                  />
                </svg>
              </div>
              <div>
                <span class="text-sm font-medium text-white">
                  {format_evidence_type(evidence_type)}
                </span>
                <span class="block text-xs text-gray-400">
                  Not collected yet
                </span>
              </div>
            </li>
          <% end %>
        </ul>
      </div>
      
    <!-- Session Status & Progress -->
      <div class="space-y-6">
        <div class="bg-white/[0.03] rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-white mb-4">
            Session Status
          </h2>
          <%= if @session do %>
            <div class="space-y-3">
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-400">Status</span>
                <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-500/10 text-green-300">
                  {format_session_status(@session.status)}
                </span>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-400">Session ID</span>
                <span class="text-sm font-mono text-white">
                  {format_session_id(@session.session_id)}
                </span>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-400">Started</span>
                <span class="text-sm text-white">
                  {format_datetime(@session.started_at)}
                </span>
              </div>
              <%= if Map.get(@session, :labs_session_id) do %>
                <div class="flex items-center justify-between">
                  <span class="text-sm text-gray-400">Labs Session</span>
                  <span class="text-sm font-mono text-white">
                    {format_session_id(@session.labs_session_id)}
                  </span>
                </div>
              <% end %>
            </div>
          <% else %>
            <div class="text-center py-4">
              <svg class="w-12 h-12 text-gray-400 mx-auto mb-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              <p class="text-sm text-gray-400 mb-3">
                No active session. Start a session to begin collecting evidence.
              </p>
              <button
                phx-click="start_session"
                class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 text-sm font-medium"
              >
                Start Session
              </button>
            </div>
          <% end %>
        </div>
        
    <!-- Learning Progress Chart -->
        <div class="bg-white/[0.03] rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-white mb-4 flex items-center gap-2">
            <svg class="w-5 h-5 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            </svg>
            Learning Progress
          </h2>
          <div class="relative h-64">
            <canvas
              id="academy-confidence-chart"
              phx-hook="AcademyConfidenceChart"
              data-confidence-history={if @session, do: Jason.encode!(%{labels: [], datasets: []}), else: nil}
              class="w-full h-full"
            >
            </canvas>
          </div>
          <p class="text-xs text-gray-400 mt-2">
            Real-time visualization of evidence confidence evolution and engagement during case execution.
          </p>
          <%= if @session do %>
            <div class="mt-4 pt-4 border-t border-white/10">
              <button
                phx-click="simulate_evidence"
                class="w-full px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 text-sm font-medium flex items-center justify-center gap-2"
              >
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4" />
                </svg>
                Add Test Evidence
              </button>
              <p class="text-xs text-gray-400 mt-1 text-center">
                Simulate evidence recording to see chart animation
              </p>
            </div>
          <% end %>
        </div>
        
    <!-- Evidence Collection Info -->
        <div class="bg-white/[0.03] rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-white mb-4">
            How Evidence Works
          </h2>
          <div class="space-y-3 text-sm text-gray-400">
            <div class="flex items-start gap-2">
              <span class="font-semibold text-white">1.</span>
              <span>Start a case session to initialize the evidence tracker</span>
            </div>
            <div class="flex items-start gap-2">
              <span class="font-semibold text-white">2.</span>
              <span>Execute analysis steps through the Labs environment</span>
            </div>
            <div class="flex items-start gap-2">
              <span class="font-semibold text-white">3.</span>
              <span>Record evidence with confidence scores as you discover findings</span>
            </div>
            <div class="flex items-start gap-2">
              <span class="font-semibold text-white">4.</span>
              <span>Track your confidence evolution over time with Chart.js visualization</span>
            </div>
            <div class="flex items-start gap-2">
              <span class="font-semibold text-white">5.</span>
              <span>Complete the session once all evidence types are collected</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp difficulty_badge(assigns) do
    ~H"""
    <span class={[
      "px-2.5 py-0.5 rounded-full text-xs font-medium",
      difficulty_badge_class(@difficulty)
    ]}>
      {format_difficulty(@difficulty)}
    </span>
    """
  end

  # -- Private Helpers --

  defp case_title(nil), do: "..."
  defp case_title(case_data), do: case_data.title

  defp tab_class(tab, active_tab) when tab == active_tab do
    "inline-block p-4 text-blue-600 border-b-2 border-blue-600 rounded-t-lg text-blue-400 border-blue-500"
  end

  defp tab_class(_tab, _active_tab) do
    "inline-block p-4 border-b-2 border-transparent rounded-t-lg hover:text-gray-600 hover:border-white/10 hover:text-gray-300 text-gray-400"
  end

  defp difficulty_badge_class(:beginner) do
    "bg-green-500/10 text-green-300"
  end

  defp difficulty_badge_class(:intermediate) do
    "bg-yellow-500/10 text-yellow-300"
  end

  defp difficulty_badge_class(:advanced) do
    "bg-red-500/10 text-red-300"
  end

  defp difficulty_badge_class(_other) do
    "bg-white/5 text-gray-300"
  end

  defp format_difficulty(:beginner), do: "Beginner"
  defp format_difficulty(:intermediate), do: "Intermediate"
  defp format_difficulty(:advanced), do: "Advanced"
  defp format_difficulty(other), do: to_string(other)

  defp format_level(:beginner), do: "Beginner"
  defp format_level(:intermediate), do: "Intermediate"
  defp format_level(:advanced), do: "Advanced"
  defp format_level(other), do: to_string(other)

  defp format_evidence_type(type) when is_binary(type) do
    type
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_criteria_key(key) when is_atom(key) do
    key
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_criteria_value(true), do: "Required"
  defp format_criteria_value(false), do: "Optional"

  defp format_criteria_value(value) when is_number(value) do
    to_string(value)
  end

  defp format_criteria_value(value), do: to_string(value)

  defp format_session_id(id) when is_binary(id) do
    if String.length(id) > 16 do
      String.slice(id, 0, 16) <> "..."
    else
      id
    end
  end

  defp format_session_id(_id), do: "N/A"

  defp format_session_status(:active), do: "Active"
  defp format_session_status(:paused), do: "Paused"
  defp format_session_status(:completed), do: "Completed"
  defp format_session_status(:failed), do: "Failed"
  defp format_session_status(other), do: to_string(other)

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_datetime(_other), do: "N/A"

  defp map_difficulty_to_level(:beginner), do: :beginner
  defp map_difficulty_to_level(:intermediate), do: :intermediate
  defp map_difficulty_to_level(:advanced), do: :advanced
  defp map_difficulty_to_level(_other), do: :intermediate

  defp get_user_id(socket) do
    case Map.get(socket.assigns, :current_user) do
      nil -> "anonymous-#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
      user -> user |> Map.get(:id, "unknown") |> to_string()
    end
  end

  defp get_submission_count(socket) do
    count = Map.get(socket.assigns, :submission_count, 0) + 1
    {count, assign(socket, :submission_count, count)}
  end
end
