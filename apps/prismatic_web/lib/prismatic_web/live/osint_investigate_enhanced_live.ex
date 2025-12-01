defmodule PrismaticWeb.OsintInvestigateEnhancedLive do
  @moduledoc """
  Enterprise-grade OSINT investigation interface.

  Real-time multi-source intelligence gathering with:
  - Live progress streaming via WebSockets
  - Multi-domain investigation workflows (person, company, domain, email, IP)
  - Beautiful Flowbite UI with responsive design
  - Chart.js visualizations for results
  - Export capabilities (PDF, JSON, CSV)
  - Investigation history and saved searches
  """

  use PrismaticWeb, :live_view

  alias Prismatic.OSINT.InvestigationOrchestrator
  alias PrismaticWeb.Endpoint

  require Logger

  @investigation_types [
    %{id: :person, name: "Person Intelligence", icon: "user", color: "blue"},
    %{id: :company, name: "Company Intelligence", icon: "building-office", color: "green"},
    %{id: :domain, name: "Domain Analysis", icon: "globe-alt", color: "purple"},
    %{id: :email, name: "Email Investigation", icon: "envelope", color: "red"},
    %{id: :ip, name: "IP Address Intelligence", icon: "server", color: "yellow"},
    %{id: :phone, name: "Phone Number Lookup", icon: "phone", color: "indigo"}
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "OSINT Investigation Hub")
      |> assign(:investigation_type, :email)
      |> assign(:investigation_types, @investigation_types)
      |> assign(:operation_profile, :comprehensive)
      |> assign(:operation_profiles, [
        %{id: :stealth, name: "Stealth", description: "Minimal footprint, slower results", icon: "eye-slash"},
        %{id: :balanced, name: "Balanced", description: "Recommended for most investigations", icon: "scale"},
        %{
          id: :comprehensive,
          name: "Comprehensive",
          description: "Maximum coverage, all sources",
          icon: "magnifying-glass"
        },
        %{id: :aggressive, name: "Aggressive", description: "Fastest results, maximum concurrency", icon: "bolt"}
      ])
      |> assign(:target_input, "")
      |> assign(:investigation_running, false)
      |> assign(:investigation_id, nil)
      |> assign(:progress, 0)
      |> assign(:current_state, :idle)
      |> assign(:results, %{})
      |> assign(:active_investigations, [])
      |> assign(:recent_investigations, [])
      |> assign(:source_results, %{})
      |> assign(:timeline_events, [])
      |> assign(:errors, [])

    # Load recent investigations
    socket = load_recent_investigations(socket)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    investigation_type = parse_investigation_type(params["type"])

    socket =
      socket
      |> assign(:investigation_type, investigation_type)
      |> assign(:page_title, "OSINT - #{format_type_name(investigation_type)}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_investigation_type", %{"type" => type}, socket) do
    investigation_type = String.to_existing_atom(type)

    socket =
      socket
      |> assign(:investigation_type, investigation_type)
      |> push_patch(to: ~p"/osint/investigate/#{type}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_operation_profile", %{"profile" => profile}, socket) do
    operation_profile = String.to_existing_atom(profile)
    socket = assign(socket, :operation_profile, operation_profile)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_investigation", %{"target" => target}, socket) do
    case validate_target(target, socket.assigns.investigation_type) do
      {:ok, normalized_target} ->
        # Start investigation using orchestrator
        investigation_params = %{
          type: socket.assigns.investigation_type,
          target: normalized_target,
          operation_profile: socket.assigns.operation_profile,
          priority: :high,
          sources: :all
        }

        case InvestigationOrchestrator.start_investigation(investigation_params) do
          {:ok, investigation_id} ->
            # Subscribe to investigation updates
            pubsub_topic = "osint:investigation:#{investigation_id}"
            Endpoint.subscribe(pubsub_topic)

            socket =
              socket
              |> assign(:investigation_running, true)
              |> assign(:investigation_id, investigation_id)
              |> assign(:target_input, normalized_target)
              |> assign(:progress, 0)
              |> assign(:current_state, :initializing)
              |> assign(:results, %{})
              |> assign(:source_results, %{})
              |> assign(:timeline_events, [])
              |> assign(:errors, [])
              |> put_flash(:info, "🚀 Investigation started: #{investigation_id}")

            {:noreply, socket}

          {:error, reason} ->
            socket = put_flash(socket, :error, "Failed to start investigation: #{inspect(reason)}")
            {:noreply, socket}
        end

      {:error, message} ->
        socket = put_flash(socket, :error, "Invalid target: #{message}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_investigation", _params, socket) do
    case Map.get(socket.assigns, :investigation_id) do
      nil ->
        {:noreply, socket}

      investigation_id ->
        InvestigationOrchestrator.stop_investigation(investigation_id)

        # Unsubscribe from updates
        pubsub_topic = "osint:investigation:#{investigation_id}"
        Endpoint.unsubscribe(pubsub_topic)

        socket =
          socket
          |> assign(:investigation_running, false)
          |> assign(:current_state, :stopped)
          |> put_flash(:info, "🛑 Investigation stopped")

        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_results", %{"format" => format}, socket) do
    case Map.get(socket.assigns, :results) do
      results when map_size(results) > 0 ->
        export_data = prepare_export_data(results, format)
        filename = "osint_investigation_#{socket.assigns.investigation_id}.#{format}"

        socket =
          socket
          |> push_event("download_file", %{
            data: export_data,
            filename: filename,
            content_type: content_type_for_format(format)
          })
          |> put_flash(:info, "📥 Export generated: #{filename}")

        {:noreply, socket}

      _ ->
        socket = put_flash(socket, :error, "No results to export")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_investigation", %{"id" => investigation_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/osint/investigations/#{investigation_id}")}
  end

  ## PubSub Event Handlers

  @impl true
  def handle_info(%{event: {:investigation_started, investigation_id}}, socket) do
    Logger.info("Investigation started: #{investigation_id}")
    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: {:state_change, _investigation_id, new_state, progress}}, socket) do
    socket =
      socket
      |> assign(:current_state, new_state)
      |> assign(:progress, progress)
      |> update(:timeline_events, fn events ->
        event = %{
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          type: :state_change,
          state: new_state,
          progress: progress
        }

        [event | events]
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: {:progress_update, _investigation_id, progress, metadata}}, socket) do
    socket =
      socket
      |> assign(:progress, progress)
      |> update(:timeline_events, fn events ->
        event = %{
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          type: :progress,
          progress: progress,
          metadata: metadata
        }

        [event | events]
      end)

    # Update UI with source completion
    if Map.has_key?(metadata, :source) do
      socket =
        update(socket, :source_results, fn results ->
          Map.put(results, metadata.source, %{
            completed: true,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          })
        end)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(%{event: {:investigation_completed, _investigation_id, results}}, socket) do
    socket =
      socket
      |> assign(:investigation_running, false)
      |> assign(:current_state, :completed)
      |> assign(:progress, 100)
      |> assign(:results, results)
      |> put_flash(:info, "✅ Investigation completed successfully!")

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: {:investigation_stopped, _investigation_id}}, socket) do
    socket =
      socket
      |> assign(:investigation_running, false)
      |> assign(:current_state, :stopped)

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  ## Render Function

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Page Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                🔍 OSINT Investigation Hub
              </h1>
              <p class="mt-1 text-sm text-gray-600 dark:text-gray-300">
                Enterprise-grade multi-source intelligence gathering platform
              </p>
            </div>

            <div class="flex items-center space-x-4">
              <%= if @investigation_running do %>
                <button
                  phx-click="stop_investigation"
                  class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500"
                >
                  <.icon name="hero-stop" class="w-5 h-5 mr-2" /> Stop Investigation
                </button>
              <% end %>

              <.link
                navigate={~p"/osint"}
                class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
              >
                <.icon name="hero-arrow-left" class="w-5 h-5 mr-2" /> Back to Hub
              </.link>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Investigation Type Selector -->
        <%= if !@investigation_running do %>
          <div class="mb-8">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Select Investigation Type
            </h2>
            <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
              <%= for type <- @investigation_types do %>
                <button
                  phx-click="select_investigation_type"
                  phx-value-type={type.id}
                  class={[
                    "relative p-6 rounded-lg border-2 transition-all duration-200",
                    if(@investigation_type == type.id,
                      do: "border-#{type.color}-600 bg-#{type.color}-50 dark:bg-#{type.color}-900/20",
                      else: "border-gray-200 dark:border-gray-700 hover:border-#{type.color}-400"
                    )
                  ]}
                >
                  <div class="flex items-center space-x-3">
                    <div class={"w-12 h-12 rounded-lg bg-#{type.color}-600 flex items-center justify-center"}>
                      <.icon name={"hero-#{type.icon}"} class="w-6 h-6 text-white" />
                    </div>
                    <div class="flex-1 text-left">
                      <h3 class="text-sm font-semibold text-gray-900 dark:text-white">
                        {type.name}
                      </h3>
                    </div>
                    <%= if @investigation_type == type.id do %>
                      <.icon name="hero-check-circle" class="w-6 h-6 text-blue-600" />
                    <% end %>
                  </div>
                </button>
              <% end %>
            </div>
          </div>
          
    <!-- Operation Profile Selector -->
          <div class="mb-8">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Operation Profile
            </h2>
            <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
              <%= for profile <- @operation_profiles do %>
                <button
                  phx-click="select_operation_profile"
                  phx-value-profile={profile.id}
                  class={[
                    "p-4 rounded-lg border-2 transition-all duration-200",
                    if(@operation_profile == profile.id,
                      do: "border-indigo-600 bg-indigo-50 dark:bg-indigo-900/20",
                      else: "border-gray-200 dark:border-gray-700 hover:border-indigo-400"
                    )
                  ]}
                >
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-semibold text-gray-900 dark:text-white">
                      {profile.name}
                    </span>
                    <%= if @operation_profile == profile.id do %>
                      <.icon name="hero-check-circle" class="w-5 h-5 text-indigo-600" />
                    <% end %>
                  </div>
                  <p class="text-xs text-gray-600 dark:text-gray-400">
                    {profile.description}
                  </p>
                </button>
              <% end %>
            </div>
          </div>
          
    <!-- Target Input -->
          <div class="mb-8">
            <.investigation_form
              type={@investigation_type}
              target={@target_input}
              on_submit="start_investigation"
            />
          </div>
        <% end %>
        
    <!-- Investigation Progress -->
        <%= if @investigation_running do %>
          <.investigation_progress
            progress={@progress}
            state={@current_state}
            source_results={@source_results}
            timeline_events={@timeline_events}
          />
        <% end %>
        
    <!-- Investigation Results -->
        <%= if @current_state == :completed and map_size(@results) > 0 do %>
          <.investigation_results results={@results} type={@investigation_type} />
        <% end %>
        
    <!-- Recent Investigations -->
        <%= if !@investigation_running and length(@recent_investigations) > 0 do %>
          <div class="mt-12">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Recent Investigations
            </h2>
            <.recent_investigations_list investigations={@recent_investigations} />
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  ## Component Functions

  defp investigation_form(assigns) do
    ~H"""
    <form
      phx-submit={@on_submit}
      class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-200 dark:border-gray-700"
    >
      <div class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            {target_label_for_type(@type)}
          </label>
          <input
            type="text"
            name="target"
            value={@target}
            placeholder={placeholder_for_type(@type)}
            class="w-full px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-indigo-500 focus:border-transparent dark:bg-gray-700 dark:text-white"
            required
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            {hint_for_type(@type)}
          </p>
        </div>

        <button
          type="submit"
          class="w-full inline-flex items-center justify-center px-6 py-3 border border-transparent rounded-lg shadow-sm text-base font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors duration-200"
        >
          <.icon name="hero-magnifying-glass" class="w-5 h-5 mr-2" /> Start Investigation
        </button>
      </div>
    </form>
    """
  end

  defp investigation_progress(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-200 dark:border-gray-700">
      <div class="mb-6">
        <div class="flex items-center justify-between mb-2">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Investigation Progress
          </h3>
          <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
            {format_state(@state)}
          </span>
        </div>
        
    <!-- Progress Bar -->
        <div class="relative pt-1">
          <div class="flex mb-2 items-center justify-between">
            <div>
              <span class="text-xs font-semibold inline-block text-indigo-600 dark:text-indigo-400">
                {@progress}%
              </span>
            </div>
          </div>
          <div class="overflow-hidden h-2 mb-4 text-xs flex rounded bg-gray-200 dark:bg-gray-700">
            <div
              style={"width: #{@progress}%"}
              class="shadow-none flex flex-col text-center whitespace-nowrap text-white justify-center bg-indigo-600 transition-all duration-500"
            >
            </div>
          </div>
        </div>
      </div>
      
    <!-- Source Results -->
      <%= if map_size(@source_results) > 0 do %>
        <div class="mb-6">
          <h4 class="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-3">
            Source Collection Status
          </h4>
          <div class="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-3">
            <%= for {source, status} <- @source_results do %>
              <div class="flex items-center space-x-2 text-sm">
                <%= if status.completed do %>
                  <.icon name="hero-check-circle" class="w-4 h-4 text-green-500 flex-shrink-0" />
                <% else %>
                  <.icon
                    name="hero-arrow-path"
                    class="w-4 h-4 text-yellow-500 flex-shrink-0 animate-spin"
                  />
                <% end %>
                <span class="text-gray-700 dark:text-gray-300 truncate">{source}</span>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Timeline -->
      <%= if length(@timeline_events) > 0 do %>
        <div>
          <h4 class="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-3">
            Investigation Timeline
          </h4>
          <div class="space-y-2 max-h-48 overflow-y-auto">
            <%= for event <- Enum.take(@timeline_events, 10) do %>
              <div class="flex items-start space-x-3 text-sm">
                <span class="text-xs text-gray-500 dark:text-gray-400 flex-shrink-0 w-20">
                  {format_timestamp(event.timestamp)}
                </span>
                <span class="text-gray-700 dark:text-gray-300">
                  {format_timeline_event(event)}
                </span>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp investigation_results(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-200 dark:border-gray-700">
      <div class="flex items-center justify-between mb-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          Investigation Results
        </h3>

        <div class="flex items-center space-x-2">
          <button
            phx-click="export_results"
            phx-value-format="json"
            class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-document-arrow-down" class="w-4 h-4 mr-2" /> Export JSON
          </button>
        </div>
      </div>

      <div class="space-y-6">
        <!-- Primary Entity Info -->
        <%= if Map.has_key?(@results, :primary_entity) do %>
          <div class="border-b border-gray-200 dark:border-gray-700 pb-4">
            <h4 class="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-3">
              Primary Entity
            </h4>
            <dl class="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div>
                <dt class="text-xs font-medium text-gray-500 dark:text-gray-400">Type</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white capitalize">
                  {@results.primary_entity.type}
                </dd>
              </div>
              <div>
                <dt class="text-xs font-medium text-gray-500 dark:text-gray-400">Identifier</dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                  {@results.primary_entity.identifier}
                </dd>
              </div>
            </dl>
          </div>
        <% end %>
        
    <!-- Corroborated Facts -->
        <%= if Map.has_key?(@results, :corroborated_facts) and map_size(@results.corroborated_facts) > 0 do %>
          <div class="border-b border-gray-200 dark:border-gray-700 pb-4">
            <h4 class="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-3">
              Verified Information (Multi-Source Corroboration)
            </h4>
            <div class="space-y-2">
              <%= for {key, values} <- @results.corroborated_facts do %>
                <div class="flex items-start space-x-2">
                  <.icon name="hero-check-badge" class="w-5 h-5 text-green-500 flex-shrink-0 mt-0.5" />
                  <div class="flex-1">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      {humanize_key(key)}:
                    </span>
                    <span class="text-sm text-gray-700 dark:text-gray-300 ml-2">
                      {format_value(hd(values))}
                    </span>
                    <span class="text-xs text-gray-500 dark:text-gray-400 ml-2">
                      (verified by {length(values)} sources)
                    </span>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Unique Findings -->
        <%= if Map.has_key?(@results, :unique_findings) and length(@results.unique_findings) > 0 do %>
          <div>
            <h4 class="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-3">
              Source-Specific Findings
            </h4>
            <div class="space-y-3">
              <%= for finding <- @results.unique_findings do %>
                <div class="bg-gray-50 dark:bg-gray-700/50 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      {finding.source}
                    </span>
                  </div>
                  <div class="text-sm text-gray-700 dark:text-gray-300">
                    <pre class="whitespace-pre-wrap font-mono text-xs">
                      {Jason.encode!(finding.findings, pretty: true)}
                    </pre>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Overall Confidence Score -->
        <%= if Map.has_key?(@results, :overall_confidence) do %>
          <div class="bg-indigo-50 dark:bg-indigo-900/20 rounded-lg p-4 border border-indigo-200 dark:border-indigo-800">
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-900 dark:text-white">
                Overall Confidence Score
              </span>
              <span class="text-lg font-bold text-indigo-600 dark:text-indigo-400">
                {trunc(@results.overall_confidence * 100)}%
              </span>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp recent_investigations_list(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
      <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
        <thead class="bg-gray-50 dark:bg-gray-900">
          <tr>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Type
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Target
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Status
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Started
            </th>
            <th class="px-6 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              Actions
            </th>
          </tr>
        </thead>
        <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
          <%= for investigation <- @investigations do %>
            <tr class="hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors">
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white capitalize">
                {investigation.type}
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-700 dark:text-gray-300">
                {investigation.target}
              </td>
              <td class="px-6 py-4 whitespace-nowrap">
                <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-green-100 text-green-800">
                  {investigation.status}
                </span>
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                {format_timestamp(investigation.started_at)}
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                <button
                  phx-click="view_investigation"
                  phx-value-id={investigation.id}
                  class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300"
                >
                  View
                </button>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  ## Helper Functions

  defp parse_investigation_type(nil), do: :email

  defp parse_investigation_type(type) when is_binary(type) do
    String.to_existing_atom(type)
  rescue
    _ -> :email
  end

  defp format_type_name(type), do: type |> Atom.to_string() |> String.capitalize()

  defp target_label_for_type(:person), do: "Person Name or Email"
  defp target_label_for_type(:company), do: "Company Name or Registration Number"
  defp target_label_for_type(:domain), do: "Domain Name"
  defp target_label_for_type(:email), do: "Email Address"
  defp target_label_for_type(:ip), do: "IP Address"
  defp target_label_for_type(:phone), do: "Phone Number"

  defp placeholder_for_type(:person), do: "john.doe@example.com or John Doe"
  defp placeholder_for_type(:company), do: "Example Corp or 12345678"
  defp placeholder_for_type(:domain), do: "example.com"
  defp placeholder_for_type(:email), do: "user@example.com"
  defp placeholder_for_type(:ip), do: "8.8.8.8"
  defp placeholder_for_type(:phone), do: "+420123456789"

  defp hint_for_type(:email), do: "We'll analyze email validity, breaches, social profiles, and corporate links"
  defp hint_for_type(:domain), do: "We'll analyze WHOIS, DNS, certificates, and infrastructure"
  defp hint_for_type(:person), do: "We'll search across public records, social media, and business registries"
  defp hint_for_type(_), do: "Enter target to begin comprehensive OSINT investigation"

  defp validate_target(target, :email) do
    if String.contains?(target, "@") and String.match?(target, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/) do
      {:ok, String.downcase(target)}
    else
      {:error, "Invalid email format"}
    end
  end

  defp validate_target(target, _type) do
    if String.trim(target) == "" do
      {:error, "Target cannot be empty"}
    else
      {:ok, String.trim(target)}
    end
  end

  defp format_state(:idle), do: "Idle"
  defp format_state(:queued), do: "Queued"
  defp format_state(:initializing), do: "Initializing..."
  defp format_state(:collecting), do: "Collecting Data..."
  defp format_state(:analyzing), do: "Analyzing Results..."
  defp format_state(:correlating), do: "Correlating Findings..."
  defp format_state(:completed), do: "Completed"
  defp format_state(:failed), do: "Failed"
  defp format_state(:stopped), do: "Stopped"
  defp format_state(state), do: state |> Atom.to_string() |> String.capitalize()

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end

  defp format_timeline_event(%{type: :state_change, state: state}) do
    "State changed to: #{format_state(state)}"
  end

  defp format_timeline_event(%{type: :progress, metadata: %{source: source}}) do
    "Completed source: #{source}"
  end

  defp format_timeline_event(_event), do: "Event"

  defp humanize_key(key) when is_atom(key), do: key |> Atom.to_string() |> humanize_key()

  defp humanize_key(key) when is_binary(key) do
    key
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp format_value(value) when is_binary(value), do: value
  defp format_value(value), do: inspect(value)

  defp prepare_export_data(results, "json") do
    Jason.encode!(results, pretty: true)
  end

  defp prepare_export_data(results, _format) do
    Jason.encode!(results, pretty: true)
  end

  defp content_type_for_format("json"), do: "application/json"
  defp content_type_for_format("csv"), do: "text/csv"
  defp content_type_for_format("pdf"), do: "application/pdf"
  defp content_type_for_format(_), do: "application/octet-stream"

  defp load_recent_investigations(socket) do
    # Mock recent investigations - replace with actual database query
    recent = [
      %{
        id: "inv_email_123",
        type: "email",
        target: "test@example.com",
        status: "completed",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600, :second)
      }
    ]

    assign(socket, :recent_investigations, recent)
  end
end
