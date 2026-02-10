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

  alias PrismaticAcademy.LearnTarget
  alias PrismaticAcademy.AIContentGenerator

  @impl true
  def mount(_params, _session, socket) do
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

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"slug" => slug}, _uri, socket) do
    case PrismaticAcademy.get_case(slug) do
      {:ok, case_data} ->
        socket =
          socket
          |> assign(:page_title, "Case: #{case_data.title}")
          |> assign(:case_data, case_data)
          |> assign(:active_tab, :overview)
          |> assign(:generated_content, nil)
          |> assign(:generated_examples, nil)
          |> assign(:loading, false)

        {:noreply, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Case not found")
          |> push_navigate(to: ~p"/academy/cases")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)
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
  def handle_info(:load_ai_content, socket) do
    case_data = socket.assigns.case_data
    target = LearnTarget.new(:case, case_data.slug)
    user_level = map_difficulty_to_level(case_data.difficulty)

    {:ok, generated_content} = AIContentGenerator.generate_content(target, user_level, :tutorial)
    {:ok, generated_examples} = AIContentGenerator.generate_examples(target, user_level)

    socket =
      socket
      |> assign(:generated_content, generated_content)
      |> assign(:generated_examples, generated_examples)
      |> assign(:loading, false)

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Breadcrumbs -->
      <nav class="mb-6">
        <ol class="flex items-center space-x-2 text-sm text-gray-500 dark:text-gray-400">
          <li>
            <.link navigate={~p"/dashboard"} class="hover:text-blue-600 dark:hover:text-blue-400">
              Home
            </.link>
          </li>
          <li><span class="mx-1">/</span></li>
          <li>
            <.link navigate={~p"/academy/cases"} class="hover:text-blue-600 dark:hover:text-blue-400">
              Academy
            </.link>
          </li>
          <li><span class="mx-1">/</span></li>
          <li>
            <.link navigate={~p"/academy/cases"} class="hover:text-blue-600 dark:hover:text-blue-400">
              Cases
            </.link>
          </li>
          <li><span class="mx-1">/</span></li>
          <li class="text-gray-900 dark:text-white font-medium">
            {case_title(@case_data)}
          </li>
        </ol>
      </nav>

      <%= if @case_data do %>
        <!-- Case Header -->
        <.case_header case_data={@case_data} session={@session} session_starting={@session_starting} />

        <!-- Tab Navigation -->
        <div class="border-b border-gray-200 dark:border-gray-700 mb-6">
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
          <p class="text-gray-500 dark:text-gray-400">Loading case data...</p>
        </div>
      <% end %>
    </div>
    """
  end

  # -- Private Components --

  defp case_header(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
      <div class="flex items-start justify-between">
        <div class="flex-1">
          <div class="flex items-center gap-3 mb-2">
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
              {@case_data.title}
            </h1>
            <.difficulty_badge difficulty={@case_data.difficulty} />
          </div>
          <p class="text-gray-600 dark:text-gray-400 mb-4">
            {@case_data.description}
          </p>
          <div class="flex items-center gap-4 text-sm text-gray-500 dark:text-gray-400">
            <span class="flex items-center gap-1">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z" />
              </svg>
              {@case_data.estimated_duration} min
            </span>
            <span class="flex items-center gap-1">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z" />
              </svg>
              Lab: {@case_data.lab_type}
            </span>
            <div class="flex items-center gap-1 flex-wrap">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M7 7h.01M7 3h5c.512 0 1.024.195 1.414.586l7 7a2 2 0 010 2.828l-7 7a2 2 0 01-2.828 0l-7-7A1.994 1.994 0 013 12V7a4 4 0 014-4z" />
              </svg>
              <%= for tag <- @case_data.tags do %>
                <span class="px-2 py-0.5 bg-gray-100 dark:bg-gray-700 rounded text-xs">
                  {tag}
                </span>
              <% end %>
            </div>
          </div>
        </div>
        <div class="ml-4 flex-shrink-0">
          <%= if @session do %>
            <div class="text-center">
              <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                Session Active
              </span>
              <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                {format_session_id(@session.session_id)}
              </p>
            </div>
          <% else %>
            <button
              phx-click="start_session"
              disabled={@session_starting}
              class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 focus:ring-4 focus:ring-blue-300 dark:focus:ring-blue-800 disabled:opacity-50 disabled:cursor-not-allowed font-medium text-sm"
            >
              <%= if @session_starting do %>
                Starting...
              <% else %>
                Start Session
              <% end %>
            </button>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Main Content -->
      <div class="lg:col-span-2 space-y-6">
        <!-- Description / Narrative -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Case Description
          </h2>
          <div class="prose prose-sm dark:prose-invert max-w-none">
            <pre class="whitespace-pre-wrap text-gray-700 dark:text-gray-300 font-sans text-sm leading-relaxed"><%= Map.get(@case_data, :narrative, @case_data.description) %></pre>
          </div>
        </div>
      </div>

      <!-- Sidebar -->
      <div class="space-y-6">
        <!-- Learning Objectives -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
            Learning Objectives
          </h3>
          <ul class="space-y-2">
            <%= for objective <- Map.get(@case_data, :learning_objectives, []) do %>
              <li class="flex items-start gap-2">
                <svg class="w-5 h-5 text-green-500 flex-shrink-0 mt-0.5" fill="currentColor" viewBox="0 0 20 20">
                  <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd" />
                </svg>
                <span class="text-sm text-gray-700 dark:text-gray-300">{objective}</span>
              </li>
            <% end %>
          </ul>
        </div>

        <!-- Prerequisites -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
            Prerequisites
          </h3>
          <%= if Map.get(@case_data, :prerequisites, []) == [] do %>
            <p class="text-sm text-gray-500 dark:text-gray-400 italic">
              No prerequisites - open to all skill levels
            </p>
          <% else %>
            <ul class="space-y-2">
              <%= for prereq <- Map.get(@case_data, :prerequisites, []) do %>
                <li class="flex items-center gap-2">
                  <svg class="w-4 h-4 text-blue-500 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
                  </svg>
                  <span class="text-sm text-gray-700 dark:text-gray-300">{prereq}</span>
                </li>
              <% end %>
            </ul>
          <% end %>
        </div>

        <!-- Success Criteria -->
        <%= if Map.get(@case_data, :success_criteria) do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
              Success Criteria
            </h3>
            <ul class="space-y-2">
              <%= for {key, value} <- Map.get(@case_data, :success_criteria, %{}) do %>
                <li class="flex items-center justify-between text-sm">
                  <span class="text-gray-600 dark:text-gray-400">{format_criteria_key(key)}</span>
                  <span class="font-medium text-gray-900 dark:text-white">{format_criteria_value(value)}</span>
                </li>
              <% end %>
            </ul>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp learn_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <%= if @loading do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
          <div class="inline-block animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600 mb-4"></div>
          <p class="text-gray-500 dark:text-gray-400">Generating learning content...</p>
        </div>
      <% else %>
        <!-- Generated Tutorial Content -->
        <%= if @generated_content do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <div class="flex items-center justify-between mb-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
                {@generated_content.title}
              </h2>
              <div class="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400">
                <span>{@generated_content.metadata.word_count} words</span>
                <span>|</span>
                <span>{@generated_content.metadata.section_count} sections</span>
                <span>|</span>
                <span>Level: {format_level(@generated_content.metadata.user_level)}</span>
                <%= if @generated_content.metadata.cache_hit do %>
                  <span class="px-1.5 py-0.5 bg-yellow-100 dark:bg-yellow-900 text-yellow-800 dark:text-yellow-200 rounded text-xs">
                    cached
                  </span>
                <% end %>
              </div>
            </div>
            <div class="prose prose-sm dark:prose-invert max-w-none">
              <pre class="whitespace-pre-wrap text-gray-700 dark:text-gray-300 font-sans text-sm leading-relaxed">{@generated_content.content}</pre>
            </div>
          </div>
        <% else %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 text-center">
            <p class="text-gray-500 dark:text-gray-400">
              Content generation unavailable. Please try again later.
            </p>
          </div>
        <% end %>

        <!-- Generated Examples -->
        <%= if @generated_examples && @generated_examples.total_examples > 0 do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Examples
              <span class="text-sm font-normal text-gray-500 dark:text-gray-400 ml-2">
                ({@generated_examples.total_examples} examples at {format_level(@generated_examples.complexity_level)} level)
              </span>
            </h2>
            <div class="space-y-4">
              <%= for example <- @generated_examples.examples do %>
                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-2">
                    {Map.get(example, :title, "Example")}
                  </h3>
                  <%= if Map.get(example, :code) do %>
                    <pre class="bg-gray-900 text-gray-100 rounded p-3 text-xs overflow-x-auto mb-2"><code>{Map.get(example, :code, "")}</code></pre>
                  <% end %>
                  <%= if Map.get(example, :explanation) do %>
                    <p class="text-sm text-gray-600 dark:text-gray-400">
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
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Required Evidence Types
        </h2>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-4">
          Complete this case by collecting the following evidence types during your session.
        </p>
        <ul class="space-y-3">
          <%= for evidence_type <- Map.get(@case_data, :evidence_types, []) do %>
            <li class="flex items-center gap-3 p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class="flex-shrink-0 w-8 h-8 flex items-center justify-center rounded-full bg-blue-100 dark:bg-blue-900">
                <svg class="w-4 h-4 text-blue-600 dark:text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
                </svg>
              </div>
              <div>
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {format_evidence_type(evidence_type)}
                </span>
                <span class="block text-xs text-gray-500 dark:text-gray-400">
                  Not collected yet
                </span>
              </div>
            </li>
          <% end %>
        </ul>
      </div>

      <!-- Session Status & Progress -->
      <div class="space-y-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Session Status
          </h2>
          <%= if @session do %>
            <div class="space-y-3">
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-400">Status</span>
                <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                  {format_session_status(@session.status)}
                </span>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-400">Session ID</span>
                <span class="text-sm font-mono text-gray-900 dark:text-white">
                  {format_session_id(@session.session_id)}
                </span>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-600 dark:text-gray-400">Started</span>
                <span class="text-sm text-gray-900 dark:text-white">
                  {format_datetime(@session.started_at)}
                </span>
              </div>
              <%= if Map.get(@session, :labs_session_id) do %>
                <div class="flex items-center justify-between">
                  <span class="text-sm text-gray-600 dark:text-gray-400">Labs Session</span>
                  <span class="text-sm font-mono text-gray-900 dark:text-white">
                    {format_session_id(@session.labs_session_id)}
                  </span>
                </div>
              <% end %>
            </div>
          <% else %>
            <div class="text-center py-4">
              <svg class="w-12 h-12 text-gray-400 mx-auto mb-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
              </svg>
              <p class="text-sm text-gray-500 dark:text-gray-400 mb-3">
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

        <!-- Evidence Collection Info -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            How Evidence Works
          </h2>
          <div class="space-y-3 text-sm text-gray-600 dark:text-gray-400">
            <div class="flex items-start gap-2">
              <span class="font-semibold text-gray-900 dark:text-white">1.</span>
              <span>Start a case session to initialize the evidence tracker</span>
            </div>
            <div class="flex items-start gap-2">
              <span class="font-semibold text-gray-900 dark:text-white">2.</span>
              <span>Execute analysis steps through the Labs environment</span>
            </div>
            <div class="flex items-start gap-2">
              <span class="font-semibold text-gray-900 dark:text-white">3.</span>
              <span>Record evidence with confidence scores as you discover findings</span>
            </div>
            <div class="flex items-start gap-2">
              <span class="font-semibold text-gray-900 dark:text-white">4.</span>
              <span>Track your confidence evolution over time with Chart.js visualization</span>
            </div>
            <div class="flex items-start gap-2">
              <span class="font-semibold text-gray-900 dark:text-white">5.</span>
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
    "inline-block p-4 text-blue-600 border-b-2 border-blue-600 rounded-t-lg dark:text-blue-500 dark:border-blue-500"
  end

  defp tab_class(_tab, _active_tab) do
    "inline-block p-4 border-b-2 border-transparent rounded-t-lg hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300 text-gray-500 dark:text-gray-400"
  end

  defp difficulty_badge_class(:beginner) do
    "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  end

  defp difficulty_badge_class(:intermediate) do
    "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  end

  defp difficulty_badge_class(:advanced) do
    "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  end

  defp difficulty_badge_class(_other) do
    "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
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
      nil -> "anonymous-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
      user -> Map.get(user, :id, "unknown") |> to_string()
    end
  end
end
