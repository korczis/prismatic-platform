defmodule PrismaticWeb.FlowbiteLive do
  @moduledoc """
  LiveView for demonstrating Flowbite LLM integration capabilities.

  Provides an interactive interface for:
  - AI-powered component generation
  - Existing component analysis and improvement
  - Component library browsing
  - Real-time preview of generated components
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Flowbite.LLM

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Flowbite AI Assistant")
     |> assign(:current_page, :ai_assistant)
     |> assign(:current_tab, "generate")
     |> assign(:description, "")
     |> assign(:provider, :anthropic)
     |> assign(:generated_component, nil)
     |> assign(:loading, false)
     |> assign(:existing_html, "")
     |> assign(:analysis_result, nil)
     |> assign(:component_categories, %{})
     |> load_component_categories()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("tab_change", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :current_tab, tab)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_description", %{"description" => description}, socket) do
    {:noreply, assign(socket, :description, String.trim(description || ""))}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_provider", %{"provider" => provider}, socket) do
    provider_atom =
      case provider do
        "anthropic" -> :anthropic
        "openai" -> :openai
        "gemini" -> :gemini
        # default fallback
        _ -> :anthropic
      end

    {:noreply, assign(socket, :provider, provider_atom)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("generate_component", _params, socket) do
    %{description: description, provider: provider} = socket.assigns

    socket =
      socket
      |> assign(:loading, true)
      |> assign(:generated_component, nil)

    # Simulate async generation
    send(self(), {:generate_component, description, provider})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_existing_html", %{"html" => html}, socket) do
    {:noreply, assign(socket, :existing_html, String.trim(html || ""))}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("analyze_component", _params, socket) do
    html = socket.assigns.existing_html

    socket =
      socket
      |> assign(:loading, true)
      |> assign(:analysis_result, nil)

    send(self(), {:analyze_component, html})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("copy_component", %{"html" => _html}, socket) do
    # In a real application, this would use a JavaScript hook to copy to clipboard
    {:noreply, put_flash(socket, :info, "Component HTML copied to clipboard!")}
  end

  @impl true
  def handle_info({:generate_component, description, provider}, socket) do
    case LLM.generate_component(description, provider) do
      {:ok, component} ->
        {:noreply,
         socket
         |> assign(:generated_component, component)
         |> assign(:loading, false)
         |> put_flash(:info, "Component generated successfully!")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:loading, false)
         |> put_flash(:error, "Failed to generate component: #{inspect(reason)}")}
    end
  end

  def handle_info({:analyze_component, html}, socket) do
    case LLM.analyze_and_improve(html) do
      {:ok, analysis} ->
        {:noreply,
         socket
         |> assign(:analysis_result, analysis)
         |> assign(:loading, false)
         |> put_flash(:info, "Component analysis completed!")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:loading, false)
         |> put_flash(:error, "Failed to analyze component: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 py-8">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Header -->
        <div class="text-center mb-8">
          <h1 class="text-3xl font-bold text-gray-900">Flowbite AI Assistant</h1>
          <p class="mt-2 text-lg text-gray-600">
            AI-powered UI component generation and analysis using Flowbite design system
          </p>
        </div>
        
    <!-- Navigation Tabs with Enhanced Accessibility -->
        <div class="border-b border-gray-200 mb-8">
          <nav class="-mb-px flex space-x-8" aria-label="Flowbite AI Assistant Tabs" role="tablist">
            <button
              phx-click="tab_change"
              phx-value-tab="generate"
              role="tab"
              aria-selected={@current_tab == "generate"}
              aria-controls="generate-panel"
              id="generate-tab"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm transition-colors focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:ring-offset-2",
                if(@current_tab == "generate",
                  do: "border-indigo-500 text-indigo-600",
                  else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
                )
              ]}
            >
              Generate Component
            </button>
            <button
              phx-click="tab_change"
              phx-value-tab="analyze"
              role="tab"
              aria-selected={@current_tab == "analyze"}
              aria-controls="analyze-panel"
              id="analyze-tab"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm transition-colors focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:ring-offset-2",
                if(@current_tab == "analyze",
                  do: "border-indigo-500 text-indigo-600",
                  else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
                )
              ]}
            >
              Analyze & Improve
            </button>
            <button
              phx-click="tab_change"
              phx-value-tab="browse"
              role="tab"
              aria-selected={@current_tab == "browse"}
              aria-controls="browse-panel"
              id="browse-tab"
              class={[
                "py-2 px-1 border-b-2 font-medium text-sm transition-colors focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:ring-offset-2",
                if(@current_tab == "browse",
                  do: "border-indigo-500 text-indigo-600",
                  else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"
                )
              ]}
            >
              Browse Components
            </button>
          </nav>
        </div>
        
    <!-- Tab Content -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
          <!-- Generate Component Tab -->
          <div
            :if={@current_tab == "generate"}
            class="space-y-6"
            role="tabpanel"
            id="generate-panel"
            aria-labelledby="generate-tab"
          >
            <div class="bg-white shadow rounded-lg p-6">
              <h2 class="text-lg font-medium text-gray-900 mb-4">Generate New Component</h2>

              <form id="generate-form" phx-submit="generate_component" class="space-y-4">
                <div>
                  <label for="description" class="block text-sm font-medium text-gray-700">
                    Component Description
                  </label>
                  <textarea
                    id="description"
                    name="description"
                    rows="3"
                    class="mt-1 block w-full border-gray-300 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
                    placeholder="Describe the component you want to generate (e.g., 'responsive dashboard card with metrics')"
                    phx-change="update_description"
                    value={@description}
                  >{@description}</textarea>
                </div>

                <div>
                  <label for="provider" class="block text-sm font-medium text-gray-700">
                    AI Provider
                  </label>
                  <select
                    id="provider"
                    name="provider"
                    class="mt-1 block w-full border-gray-300 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
                    phx-change="update_provider"
                  >
                    <option value="anthropic" selected={@provider == :anthropic}>
                      Anthropic (Claude)
                    </option>
                    <option value="openai" selected={@provider == :openai}>OpenAI</option>
                    <option value="gemini" selected={@provider == :gemini}>Google Gemini</option>
                  </select>
                </div>

                <button
                  type="submit"
                  disabled={@loading or @description == ""}
                  class="w-full bg-indigo-600 text-white px-4 py-2 rounded-md text-sm font-medium hover:bg-indigo-700 disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  <%= if @loading do %>
                    <div class="flex items-center justify-center">
                      <svg
                        class="animate-spin -ml-1 mr-3 h-5 w-5 text-white"
                        xmlns="http://www.w3.org/2000/svg"
                        fill="none"
                        viewBox="0 0 24 24"
                      >
                        <circle
                          class="opacity-25"
                          cx="12"
                          cy="12"
                          r="10"
                          stroke="currentColor"
                          stroke-width="4"
                        >
                        </circle>
                        <path
                          class="opacity-75"
                          fill="currentColor"
                          d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                        >
                        </path>
                      </svg>
                      Generating...
                    </div>
                  <% else %>
                    Generate Component
                  <% end %>
                </button>
              </form>
            </div>
          </div>
          
    <!-- Analyze Component Tab -->
          <div
            :if={@current_tab == "analyze"}
            class="space-y-6"
            role="tabpanel"
            id="analyze-panel"
            aria-labelledby="analyze-tab"
          >
            <div class="bg-white shadow rounded-lg p-6">
              <h2 class="text-lg font-medium text-gray-900 mb-4">Analyze Existing Component</h2>

              <form phx-submit="analyze_component" class="space-y-4">
                <div>
                  <label for="existing_html" class="block text-sm font-medium text-gray-700">
                    HTML Content
                  </label>
                  <textarea
                    id="existing_html"
                    name="html"
                    rows="6"
                    class="mt-1 block w-full border-gray-300 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm font-mono text-xs"
                    placeholder="Paste your HTML content here..."
                    phx-change="update_existing_html"
                    value={@existing_html}
                  >{@existing_html}</textarea>
                </div>

                <button
                  type="submit"
                  disabled={@loading or @existing_html == ""}
                  class="w-full bg-green-600 text-white px-4 py-2 rounded-md text-sm font-medium hover:bg-green-700 disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  <%= if @loading do %>
                    <div class="flex items-center justify-center">
                      <svg
                        class="animate-spin -ml-1 mr-3 h-5 w-5 text-white"
                        xmlns="http://www.w3.org/2000/svg"
                        fill="none"
                        viewBox="0 0 24 24"
                      >
                        <circle
                          class="opacity-25"
                          cx="12"
                          cy="12"
                          r="10"
                          stroke="currentColor"
                          stroke-width="4"
                        >
                        </circle>
                        <path
                          class="opacity-75"
                          fill="currentColor"
                          d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                        >
                        </path>
                      </svg>
                      Analyzing...
                    </div>
                  <% else %>
                    Analyze & Improve
                  <% end %>
                </button>
              </form>
            </div>
          </div>
          
    <!-- Browse Components Tab -->
          <div
            :if={@current_tab == "browse"}
            class="space-y-6"
            role="tabpanel"
            id="browse-panel"
            aria-labelledby="browse-tab"
          >
            <div class="bg-white shadow rounded-lg p-6">
              <h2 class="text-lg font-medium text-gray-900 mb-4">Component Categories</h2>

              <div class="space-y-4">
                <div
                  :for={{category, components} <- @component_categories}
                  class="border rounded-lg p-4"
                >
                  <h3 class="font-medium text-gray-900 capitalize mb-2">{category}</h3>
                  <div class="flex flex-wrap gap-2">
                    <span
                      :for={component <- components}
                      class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-indigo-100 text-indigo-800"
                    >
                      {component}
                    </span>
                  </div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Results Panel -->
          <div class="space-y-6">
            <!-- Generated Component Result -->
            <div :if={@generated_component} class="bg-white shadow rounded-lg overflow-hidden">
              <div class="px-6 py-4 border-b border-gray-200">
                <div class="flex items-center justify-between">
                  <h3 class="text-lg font-medium text-gray-900">Generated Component</h3>
                  <button
                    phx-click="copy_component"
                    phx-value-html={@generated_component.html}
                    class="text-sm text-indigo-600 hover:text-indigo-500"
                  >
                    Copy HTML
                  </button>
                </div>
              </div>

              <div class="p-6 space-y-4">
                <div>
                  <h4 class="text-sm font-medium text-gray-900 mb-2">Description</h4>
                  <p class="text-sm text-gray-600">{@generated_component.description}</p>
                </div>

                <div>
                  <h4 class="text-sm font-medium text-gray-900 mb-2">Components Used</h4>
                  <div class="flex flex-wrap gap-2">
                    <span
                      :for={component <- @generated_component.components_used}
                      class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-blue-100 text-blue-800"
                    >
                      {component}
                    </span>
                  </div>
                </div>

                <div>
                  <h4 class="text-sm font-medium text-gray-900 mb-2">Preview</h4>
                  <div class="border border-gray-200 rounded-lg p-4 bg-gray-50">
                    {Phoenix.HTML.raw(@generated_component.html)}
                  </div>
                </div>

                <div>
                  <h4 class="text-sm font-medium text-gray-900 mb-2">HTML Code</h4>
                  <pre class="text-xs bg-gray-800 text-green-400 p-4 rounded-lg overflow-x-auto"><%= @generated_component.html %></pre>
                </div>
              </div>
            </div>
            
    <!-- Analysis Result -->
            <div :if={@analysis_result} class="bg-white shadow rounded-lg overflow-hidden">
              <div class="px-6 py-4 border-b border-gray-200">
                <h3 class="text-lg font-medium text-gray-900">Analysis Results</h3>
              </div>

              <div class="p-6 space-y-4">
                <div class="flex items-center justify-between">
                  <span class="text-sm font-medium text-gray-900">Flowbite Score</span>
                  <span class={[
                    "text-sm font-bold",
                    if(@analysis_result.flowbite_score >= 80,
                      do: "text-green-600",
                      else:
                        if(@analysis_result.flowbite_score >= 60,
                          do: "text-yellow-600",
                          else: "text-red-600"
                        )
                    )
                  ]}>
                    {@analysis_result.flowbite_score}%
                  </span>
                </div>

                <div>
                  <h4 class="text-sm font-medium text-gray-900 mb-2">Suggested Improvements</h4>
                  <ul class="text-sm text-gray-600 space-y-1">
                    <li :for={improvement <- @analysis_result.improvements} class="flex items-start">
                      <svg
                        class="w-4 h-4 text-yellow-500 mt-0.5 mr-2 flex-shrink-0"
                        fill="currentColor"
                        viewBox="0 0 20 20"
                      >
                        <path
                          fill-rule="evenodd"
                          d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                          clip-rule="evenodd"
                        />
                      </svg>
                      {improvement}
                    </li>
                  </ul>
                </div>

                <div>
                  <h4 class="text-sm font-medium text-gray-900 mb-2">Improved Version</h4>
                  <div class="border border-gray-200 rounded-lg p-4 bg-gray-50 mb-4">
                    {Phoenix.HTML.raw(@analysis_result.improved_html)}
                  </div>
                  <pre class="text-xs bg-gray-800 text-green-400 p-4 rounded-lg overflow-x-auto"><%= @analysis_result.improved_html %></pre>
                </div>
              </div>
            </div>
            
    <!-- Default help text -->
            <div
              :if={!@generated_component and !@analysis_result and !@loading}
              class="bg-white shadow rounded-lg p-6"
            >
              <div class="text-center text-gray-500">
                <svg
                  class="w-12 h-12 mx-auto mb-4 text-gray-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13 10V3L4 14h7v7l9-11h-7z"
                  />
                </svg>
                <h3 class="text-lg font-medium text-gray-900 mb-2">AI-Powered UI Generation</h3>
                <p class="text-sm">
                  Generate beautiful Flowbite components or analyze existing HTML for improvements using AI.
                </p>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp load_component_categories(socket) do
    case LLM.list_component_categories() do
      {:ok, categories} ->
        assign(socket, :component_categories, categories)

      {:error, _reason} ->
        # Use fallback categories
        assign(socket, :component_categories, %{
          "forms" => ["input", "select", "checkbox", "radio", "textarea"],
          "navigation" => ["navbar", "sidebar", "breadcrumb", "pagination"],
          "data-display" => ["table", "card", "list", "badge"],
          "actions" => ["button", "dropdown", "modal", "tooltip"]
        })
    end
  end
end
