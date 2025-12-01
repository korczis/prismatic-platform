defmodule PrismaticWeb.Ops.WhiteOpsLive do
  @moduledoc """
  White Ops operational interface for executing ethical intelligence applications.

  Provides access to all White Ops society applications with full prompt
  execution capabilities and real-time result display.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Apps.WhiteOps.AcademicResearchCoordinatorApp
  alias Prismatic.Apps.WhiteOps.AnomalyScannerApp
  alias Prismatic.Apps.WhiteOps.ComplianceVerifierApp
  alias Prismatic.Apps.WhiteOps.DataPrivacyScannerApp
  alias Prismatic.Apps.WhiteOps.EthicsReviewerApp
  alias Prismatic.Apps.WhiteOps.LegalFrameworkAnalyzerApp
  alias Prismatic.Apps.WhiteOps.MediaMonitorApp
  alias Prismatic.Apps.WhiteOps.PublicRecordsAnalyzerApp
  alias Prismatic.Apps.WhiteOps.ReconnaissanceApp
  alias Prismatic.Apps.WhiteOps.TransparencyReporterApp
  alias Prismatic.Societies.WhiteOpsSociety

  @applications [
    %{
      id: "reconnaissance",
      module: ReconnaissanceApp,
      icon: "hero-magnifying-glass",
      color: "blue"
    },
    %{
      id: "anomaly_scanner",
      module: AnomalyScannerApp,
      icon: "hero-exclamation-triangle",
      color: "yellow"
    },
    %{
      id: "compliance_verifier",
      module: ComplianceVerifierApp,
      icon: "hero-shield-check",
      color: "green"
    },
    %{
      id: "public_records",
      module: PublicRecordsAnalyzerApp,
      icon: "hero-document-magnifying-glass",
      color: "indigo"
    },
    %{
      id: "media_monitor",
      module: MediaMonitorApp,
      icon: "hero-newspaper",
      color: "purple"
    },
    %{
      id: "academic_research",
      module: AcademicResearchCoordinatorApp,
      icon: "hero-academic-cap",
      color: "cyan"
    },
    %{
      id: "legal_framework",
      module: LegalFrameworkAnalyzerApp,
      icon: "hero-scale",
      color: "orange"
    },
    %{
      id: "transparency_reporter",
      module: TransparencyReporterApp,
      icon: "hero-eye",
      color: "teal"
    },
    %{
      id: "ethics_reviewer",
      module: EthicsReviewerApp,
      icon: "hero-hand-raised",
      color: "pink"
    },
    %{
      id: "data_privacy",
      module: DataPrivacyScannerApp,
      icon: "hero-lock-closed",
      color: "gray"
    }
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to White Ops society updates
      WhiteOpsSociety.subscribe()

      # Check society health
      send(self(), :check_society_status)
    end

    {:ok,
     socket
     |> assign(:applications, load_applications())
     |> assign(:selected_app, nil)
     |> assign(:selected_prompt, nil)
     |> assign(:executing, false)
     |> assign(:execution_result, nil)
     |> assign(:form_params, %{})
     |> assign(:society_status, :checking)
     |> assign(:execution_history, [])}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    app_id = params["app"]
    prompt_id = params["prompt"]

    socket =
      if app_id do
        select_application(socket, app_id, prompt_id)
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_app", %{"app_id" => app_id}, socket) do
    # Navigate to SEO-friendly dedicated execution route
    route = get_app_execution_route(app_id)
    {:noreply, push_navigate(socket, to: route)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_prompt", %{"prompt_id" => prompt_id}, socket) do
    app_id = socket.assigns.selected_app.id

    {:noreply,
     socket
     |> select_prompt(prompt_id)
     |> push_patch(to: ~p"/ops/white?app=#{app_id}&prompt=#{prompt_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_params", %{"params" => params}, socket) do
    {:noreply, assign(socket, :form_params, params)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_prompt", _params, socket) do
    {:noreply, execute_selected_prompt(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_results", _params, socket) do
    {:noreply,
     socket
     |> assign(:execution_result, nil)
     |> assign(:executing, false)}
  end

  @impl true
  def handle_info(:check_society_status, socket) do
    status =
      try do
        case GenServer.call(WhiteOpsSociety, :health_check, 5000) do
          %{status: status} -> status
          _ -> :unknown
        end
      catch
        :exit, _ -> :offline
      end

    {:noreply, assign(socket, :society_status, status)}
  end

  @impl true
  def handle_info({:execution_complete, result}, socket) do
    history_entry = %{
      app: socket.assigns.selected_app.metadata.name,
      prompt: socket.assigns.selected_prompt.name,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      success: match?({:ok, _}, result)
    }

    {:noreply,
     socket
     |> assign(:executing, false)
     |> assign(:execution_result, result)
     |> update(:execution_history, &[history_entry | &1])}
  end

  @impl true
  def handle_info({:society_broadcast, _message}, socket) do
    # Handle real-time updates from society
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <.link
                navigate="/ops"
                class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
              >
                <.icon name="hero-arrow-left" class="h-5 w-5" />
              </.link>

              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center space-x-2">
                  <.icon name="hero-sun" class="h-6 w-6" />
                  <span>White Ops Command</span>
                </h1>
                <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                  Ethical intelligence operations within legal frameworks
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <span class={[
                "px-3 py-1 rounded-full text-xs font-medium",
                society_status_class(@society_status)
              ]}>
                Society: {society_status_text(@society_status)}
              </span>

              <div class="text-sm text-gray-500 dark:text-gray-400">
                History: {@execution_history |> length()} ops
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Applications List -->
          <div class="lg:col-span-1">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Applications
              </h2>

              <div class="space-y-2">
                <%= for app <- @applications do %>
                  <button
                    phx-click="select_app"
                    phx-value-app_id={app.id}
                    class={[
                      "w-full text-left p-3 rounded-lg transition-colors",
                      "flex items-center space-x-3",
                      if(@selected_app && @selected_app.id == app.id,
                        do: "bg-blue-50 dark:bg-blue-900 border border-blue-200 dark:border-blue-700",
                        else: "hover:bg-gray-50 dark:hover:bg-gray-700 border border-gray-200 dark:border-gray-700"
                      )
                    ]}
                  >
                    <div class={"p-2 rounded-lg bg-#{app.color}-100 dark:bg-#{app.color}-900"}>
                      <.icon
                        name={app.icon}
                        class={"h-5 w-5 text-#{app.color}-600 dark:text-#{app.color}-400"}
                      />
                    </div>

                    <div class="flex-1">
                      <div class="font-medium text-gray-900 dark:text-white">
                        {app.metadata.name}
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400">
                        {app.metadata.tags |> Enum.join(", ")}
                      </div>
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Prompt Selection and Execution -->
          <div class="lg:col-span-2">
            <%= if @selected_app do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
                <!-- App Header -->
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                  <div class="flex items-start justify-between">
                    <div>
                      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                        {@selected_app.metadata.name}
                      </h3>
                      <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                        {@selected_app.metadata.description}
                      </p>
                    </div>

                    <div class="text-xs text-gray-500 dark:text-gray-400">
                      v{@selected_app.metadata.version}
                    </div>
                  </div>
                </div>
                
    <!-- Prompt Selection -->
                <div class="px-6 py-4">
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                    Select Operation
                  </label>

                  <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    <%= for prompt <- @selected_app.prompts do %>
                      <button
                        phx-click="select_prompt"
                        phx-value-prompt_id={prompt.id}
                        class={[
                          "p-3 rounded-lg border text-left transition-colors",
                          if(@selected_prompt && @selected_prompt.id == prompt.id,
                            do: "border-blue-500 bg-blue-50 dark:bg-blue-900 dark:border-blue-400",
                            else: "border-gray-200 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700"
                          )
                        ]}
                      >
                        <div class="font-medium text-gray-900 dark:text-white">
                          {prompt.name}
                        </div>
                        <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                          {prompt.description}
                        </div>
                      </button>
                    <% end %>
                  </div>
                </div>
                
    <!-- Prompt Parameters -->
                <%= if @selected_prompt do %>
                  <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
                    <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-4">
                      Operation Parameters
                    </h4>

                    <form phx-change="update_params">
                      <div class="space-y-4">
                        <%= for param <- @selected_prompt.parameters do %>
                          <div>
                            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                              {param.name}
                              <%= if param.required do %>
                                <span class="text-red-500">*</span>
                              <% end %>
                            </label>

                            {render_param_input(param, @form_params)}

                            <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
                              {param.description}
                            </p>
                          </div>
                        <% end %>
                      </div>
                    </form>
                    
    <!-- Execute Button -->
                    <div class="mt-6">
                      <button
                        phx-click="execute_prompt"
                        disabled={@executing}
                        class={[
                          "w-full px-4 py-2 rounded-lg font-medium transition-colors",
                          "flex items-center justify-center space-x-2",
                          if(@executing,
                            do: "bg-gray-300 text-gray-500 cursor-not-allowed",
                            else: "bg-blue-600 text-white hover:bg-blue-700"
                          )
                        ]}
                      >
                        <%= if @executing do %>
                          <.icon name="hero-arrow-path" class="h-5 w-5 animate-spin" />
                          <span>Executing...</span>
                        <% else %>
                          <.icon name="hero-play" class="h-5 w-5" />
                          <span>Execute Operation</span>
                        <% end %>
                      </button>
                    </div>
                  </div>
                <% end %>
                
    <!-- Execution Results -->
                <%= if @execution_result do %>
                  <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
                    <div class="flex items-center justify-between mb-4">
                      <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300">
                        Operation Results
                      </h4>

                      <button
                        phx-click="clear_results"
                        class="text-sm text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
                      >
                        Clear
                      </button>
                    </div>

                    <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
                      {render_execution_result(@execution_result, @selected_app)}
                    </div>
                  </div>
                <% end %>
              </div>
            <% else %>
              <!-- No App Selected -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
                <.icon name="hero-cursor-arrow-rays" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
                <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                  Select an Application
                </h3>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Choose an application from the list to begin operations
                </p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp load_applications do
    Enum.map(@applications, fn app ->
      metadata = app.module.metadata()
      prompts = app.module.list_prompts()

      Map.merge(app, %{
        metadata: metadata,
        prompts: prompts
      })
    end)
  end

  defp select_application(socket, app_id, prompt_id) do
    app = Enum.find(socket.assigns.applications, &(&1.id == app_id))

    if app do
      socket
      |> assign(:selected_app, app)
      |> assign(:selected_prompt, nil)
      |> assign(:execution_result, nil)
      |> assign(:form_params, %{})
      |> then(fn socket ->
        if prompt_id do
          select_prompt(socket, prompt_id)
        else
          socket
        end
      end)
    else
      socket
    end
  end

  defp select_prompt(socket, prompt_id) do
    prompt = Enum.find(socket.assigns.selected_app.prompts, &(&1.id == prompt_id))

    if prompt do
      # Initialize form with default values
      default_params =
        Map.new(prompt.parameters, fn param ->
          {param.name, param.default}
        end)

      socket
      |> assign(:selected_prompt, prompt)
      |> assign(:form_params, default_params)
      |> assign(:execution_result, nil)
    else
      socket
    end
  end

  defp execute_selected_prompt(socket) do
    if socket.assigns.selected_prompt && !socket.assigns.executing do
      self = self()
      app_module = socket.assigns.selected_app.module
      prompt_id = socket.assigns.selected_prompt.id
      params = socket.assigns.form_params

      Task.async(fn ->
        result = app_module.run(prompt_id, params)
        send(self, {:execution_complete, result})
      end)

      assign(socket, :executing, true)
    else
      socket
    end
  end

  defp render_param_input(%{type: :string} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="text"
      name={"params[#{@param.name}]"}
      value={@value}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(%{type: :integer} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="number"
      name={"params[#{@param.name}]"}
      value={@value}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(%{type: :list} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || []}

    ~H"""
    <select
      multiple
      name={"params[#{@param.name}][]"}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    >
      <%= for option <- @param.default || [] do %>
        <option value={option} selected={option in @value}>
          {option}
        </option>
      <% end %>
    </select>
    """
  end

  defp render_param_input(param, form_params) do
    # Fallback for other types
    render_param_input(%{param | type: :string}, form_params)
  end

  defp render_execution_result({:ok, result}, app) do
    rendered = app.module.render_result(result)
    assigns = %{rendered: rendered, result: result}

    ~H"""
    <div>
      <%= case @rendered.type do %>
        <% :markdown -> %>
          <div class="prose prose-sm dark:prose-invert max-w-none">
            {raw(Earmark.as_html!(@rendered.content))}
          </div>
        <% :json -> %>
          <pre class="text-xs bg-gray-100 dark:bg-gray-800 p-3 rounded overflow-x-auto">
            <code>{Jason.encode!(@rendered.content, pretty: true)}</code>
          </pre>
        <% :table -> %>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead>
                <tr>
                  <%= for header <- @rendered.content.headers do %>
                    <th class="px-3 py-2 text-left text-xs font-medium text-gray-500 uppercase">
                      {header}
                    </th>
                  <% end %>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for row <- @rendered.content.rows do %>
                  <tr>
                    <%= for cell <- row do %>
                      <td class="px-3 py-2 text-sm text-gray-900 dark:text-gray-100">
                        {cell}
                      </td>
                    <% end %>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% _ -> %>
          <div class="text-sm text-gray-700 dark:text-gray-300">
            <pre>{inspect(@result, pretty: true)}</pre>
          </div>
      <% end %>
    </div>
    """
  end

  defp render_execution_result({:error, reason}, _app) do
    assigns = %{reason: reason}

    ~H"""
    <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-exclamation-circle" class="h-5 w-5 text-red-600 dark:text-red-400 mt-0.5" />
        <div>
          <h5 class="text-sm font-medium text-red-800 dark:text-red-200">
            Operation Failed
          </h5>
          <p class="text-sm text-red-700 dark:text-red-300 mt-1">
            {inspect(@reason)}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp society_status_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp society_status_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp society_status_class(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp society_status_class(:offline), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
  defp society_status_class(_), do: "bg-gray-100 text-gray-500 dark:bg-gray-700 dark:text-gray-400"

  defp society_status_text(:healthy), do: "Operational"
  defp society_status_text(:degraded), do: "Degraded"
  defp society_status_text(:critical), do: "Critical"
  defp society_status_text(:offline), do: "Offline"
  defp society_status_text(:checking), do: "Checking..."
  defp society_status_text(_), do: "Unknown"

  # Map application IDs to SEO-friendly execution routes
  defp get_app_execution_route("reconnaissance"), do: "/ops/white/reconnaissance"
  defp get_app_execution_route("anomaly_scanner"), do: "/ops/white/anomaly-scanner"
  defp get_app_execution_route("compliance_verifier"), do: "/ops/white/compliance-verifier"
  defp get_app_execution_route("public_records"), do: "/ops/white/public-records"
  defp get_app_execution_route("media_monitor"), do: "/ops/white/media-monitor"
  defp get_app_execution_route("academic_research"), do: "/ops/white/academic-research"
  defp get_app_execution_route("legal_framework"), do: "/ops/white/legal-framework"
  defp get_app_execution_route("transparency_reporter"), do: "/ops/white/transparency-reporter"
  defp get_app_execution_route("ethics_reviewer"), do: "/ops/white/ethics-reviewer"
  defp get_app_execution_route("data_privacy"), do: "/ops/white/data-privacy"
  defp get_app_execution_route(app_id), do: "/ops/white/#{String.replace(app_id, "_", "-")}"
end
