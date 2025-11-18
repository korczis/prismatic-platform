defmodule PrismaticWeb.Labs.NewLive do
  @moduledoc """
  Labs Creation LiveView.

  Provides interface for creating new experimental cognitive model labs including:
  - Lab configuration and setup
  - Cognitive model selection
  - Experiment parameter definition
  - Resource allocation
  - Initial data setup
  - Lab environment preparation
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Create New Lab")
      |> assign(:current_page, :labs)
      |> assign(:step, 1)
      |> assign(:total_steps, 4)
      |> assign(:loading, false)
      |> assign(:error, nil)
      |> assign(:form_data, %{})
      |> assign(:validation_errors, %{})
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("next_step", _params, socket) do
    if socket.assigns.step < socket.assigns.total_steps do
      {:noreply, assign(socket, :step, socket.assigns.step + 1)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("prev_step", _params, socket) do
    if socket.assigns.step > 1 do
      {:noreply, assign(socket, :step, socket.assigns.step - 1)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("update_form", %{"field" => field, "value" => value}, socket) do
    form_data = Map.put(socket.assigns.form_data, field, value)
    {:noreply, assign(socket, :form_data, form_data)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_lab", %{"lab" => _lab_params}, socket) do
    # Mock lab creation
    lab_id = "lab_#{System.unique_integer()}"

    socket =
      socket
      |> put_flash(:success, "Lab created successfully: #{lab_id}")
      |> push_navigate(to: "/labs/#{lab_id}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_creation", _params, socket) do
    {:noreply, push_navigate(socket, to: "/labs")}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:labs}
          current_path="/labs/new"
          page_title="Create New Lab"
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🧪 Create New Concept Lab"
          subtitle="Set up experimental cognitive model development environment"
        />
      </div>
      
    <!-- Progress Indicator -->
      <div class="max-w-3xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white">
              Lab Creation Progress
            </h3>
            <span class="text-sm text-gray-500 dark:text-gray-400">
              Step {@step} of {@total_steps}
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
            <div
              class="bg-gradient-to-r from-indigo-500 to-purple-600 h-2 rounded-full transition-all duration-300"
              style={"width: #{(@step / @total_steps) * 100}%"}
            >
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-3xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <%= case @step do %>
            <% 1 -> %>
              <.step_basic_info {assigns} />
            <% 2 -> %>
              <.step_cognitive_model {assigns} />
            <% 3 -> %>
              <.step_experiment_config {assigns} />
            <% 4 -> %>
              <.step_review_create {assigns} />
            <% _ -> %>
              <.step_basic_info {assigns} />
          <% end %>
          
    <!-- Navigation Buttons -->
          <div class="flex items-center justify-between mt-8 pt-6 border-t border-gray-200 dark:border-gray-700">
            <div>
              <%= if @step > 1 do %>
                <button
                  phx-click="prev_step"
                  class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
                >
                  <.icon name="hero-arrow-left" class="w-4 h-4 mr-2" /> Previous
                </button>
              <% else %>
                <button
                  phx-click="cancel_creation"
                  class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
                >
                  <.icon name="hero-x-mark" class="w-4 h-4 mr-2" /> Cancel
                </button>
              <% end %>
            </div>
            <div>
              <%= if @step < @total_steps do %>
                <button
                  phx-click="next_step"
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
                >
                  Next <.icon name="hero-arrow-right" class="w-4 h-4 ml-2" />
                </button>
              <% else %>
                <button
                  phx-click="create_lab"
                  phx-value-lab={Jason.encode!(@form_data)}
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-green-600 hover:bg-green-700"
                >
                  <.icon name="hero-beaker" class="w-4 h-4 mr-2" /> Create Lab
                </button>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Step Components

  defp step_basic_info(assigns) do
    ~H"""
    <div class="space-y-6">
      <div>
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
          Basic Lab Information
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          Provide basic information about your experimental lab
        </p>
      </div>

      <div class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
            Lab Name
          </label>
          <input
            type="text"
            phx-change="update_form"
            phx-value-field="name"
            value={Map.get(@form_data, "name", "")}
            class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
            placeholder="e.g., Advanced OSINT Cognitive Model"
          />
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
            Description
          </label>
          <textarea
            phx-change="update_form"
            phx-value-field="description"
            rows="4"
            class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
            placeholder="Describe the purpose and goals of this experimental lab"
          >{Map.get(@form_data, "description", "")}</textarea>
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
            Research Domain
          </label>
          <select
            phx-change="update_form"
            phx-value-field="domain"
            class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">Select a domain</option>
            <option value="osint" selected={Map.get(@form_data, "domain") == "osint"}>
              OSINT & Intelligence
            </option>
            <option value="nlp" selected={Map.get(@form_data, "domain") == "nlp"}>
              Natural Language Processing
            </option>
            <option value="reasoning" selected={Map.get(@form_data, "domain") == "reasoning"}>
              Logical Reasoning
            </option>
            <option value="multimodal" selected={Map.get(@form_data, "domain") == "multimodal"}>
              Multimodal AI
            </option>
            <option value="agents" selected={Map.get(@form_data, "domain") == "agents"}>
              Agent Systems
            </option>
          </select>
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
            Priority Level
          </label>
          <select
            phx-change="update_form"
            phx-value-field="priority"
            class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="low" selected={Map.get(@form_data, "priority") == "low"}>
              Low Priority
            </option>
            <option value="medium" selected={Map.get(@form_data, "priority") == "medium"}>
              Medium Priority
            </option>
            <option value="high" selected={Map.get(@form_data, "priority") == "high"}>
              High Priority
            </option>
            <option value="critical" selected={Map.get(@form_data, "priority") == "critical"}>
              Critical Priority
            </option>
          </select>
        </div>
      </div>
    </div>
    """
  end

  defp step_cognitive_model(assigns) do
    ~H"""
    <div class="space-y-6">
      <div>
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
          Cognitive Model Configuration
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          Select and configure the cognitive models for your experiments
        </p>
      </div>

      <div class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
            Base Cognitive Architecture
          </label>
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <%= for model <- @available_models do %>
              <div
                class={[
                  "border-2 rounded-lg p-4 cursor-pointer transition-colors",
                  if(Map.get(@form_data, "model") == model.id,
                    do: "border-indigo-500 bg-indigo-50 dark:bg-indigo-900/20",
                    else: "border-gray-200 dark:border-gray-700 hover:border-gray-300"
                  )
                ]}
                phx-click="update_form"
                phx-value-field="model"
                phx-value-value={model.id}
              >
                <div class="flex items-center justify-between mb-2">
                  <h4 class="text-base font-medium text-gray-900 dark:text-white">
                    {model.name}
                  </h4>
                  <span class="text-2xl">{model.icon}</span>
                </div>
                <p class="text-sm text-gray-600 dark:text-gray-300">
                  {model.description}
                </p>
                <div class="mt-2 flex items-center space-x-2">
                  <%= for capability <- model.capabilities do %>
                    <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
                      {capability}
                    </span>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
            Model Parameters
          </label>
          <div class="mt-2 grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label class="block text-xs text-gray-500 dark:text-gray-400">Learning Rate</label>
              <input
                type="number"
                phx-change="update_form"
                phx-value-field="learning_rate"
                value={Map.get(@form_data, "learning_rate", "0.001")}
                step="0.001"
                min="0"
                max="1"
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>
            <div>
              <label class="block text-xs text-gray-500 dark:text-gray-400">Batch Size</label>
              <input
                type="number"
                phx-change="update_form"
                phx-value-field="batch_size"
                value={Map.get(@form_data, "batch_size", "32")}
                min="1"
                max="1024"
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp step_experiment_config(assigns) do
    ~H"""
    <div class="space-y-6">
      <div>
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
          Experiment Configuration
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          Configure experimental parameters and resource allocation
        </p>
      </div>

      <div class="space-y-4">
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
            Experiment Type
          </label>
          <select
            phx-change="update_form"
            phx-value-field="experiment_type"
            class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">Select experiment type</option>
            <option value="training" selected={Map.get(@form_data, "experiment_type") == "training"}>
              Model Training
            </option>
            <option
              value="evaluation"
              selected={Map.get(@form_data, "experiment_type") == "evaluation"}
            >
              Model Evaluation
            </option>
            <option
              value="comparison"
              selected={Map.get(@form_data, "experiment_type") == "comparison"}
            >
              Model Comparison
            </option>
            <option
              value="optimization"
              selected={Map.get(@form_data, "experiment_type") == "optimization"}
            >
              Hyperparameter Optimization
            </option>
          </select>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
              CPU Cores
            </label>
            <input
              type="number"
              phx-change="update_form"
              phx-value-field="cpu_cores"
              value={Map.get(@form_data, "cpu_cores", "4")}
              min="1"
              max="32"
              class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
            />
          </div>
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
              Memory (GB)
            </label>
            <input
              type="number"
              phx-change="update_form"
              phx-value-field="memory_gb"
              value={Map.get(@form_data, "memory_gb", "8")}
              min="1"
              max="128"
              class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
            />
          </div>
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
            Storage Requirements
          </label>
          <select
            phx-change="update_form"
            phx-value-field="storage"
            class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="1gb" selected={Map.get(@form_data, "storage") == "1gb"}>1 GB</option>
            <option value="5gb" selected={Map.get(@form_data, "storage") == "5gb"}>5 GB</option>
            <option value="10gb" selected={Map.get(@form_data, "storage") == "10gb"}>10 GB</option>
            <option value="50gb" selected={Map.get(@form_data, "storage") == "50gb"}>50 GB</option>
            <option value="100gb" selected={Map.get(@form_data, "storage") == "100gb"}>100 GB</option>
          </select>
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
            Expected Duration
          </label>
          <select
            phx-change="update_form"
            phx-value-field="duration"
            class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="1h" selected={Map.get(@form_data, "duration") == "1h"}>1 Hour</option>
            <option value="4h" selected={Map.get(@form_data, "duration") == "4h"}>4 Hours</option>
            <option value="1d" selected={Map.get(@form_data, "duration") == "1d"}>1 Day</option>
            <option value="1w" selected={Map.get(@form_data, "duration") == "1w"}>1 Week</option>
            <option value="1m" selected={Map.get(@form_data, "duration") == "1m"}>1 Month</option>
          </select>
        </div>
      </div>
    </div>
    """
  end

  defp step_review_create(assigns) do
    ~H"""
    <div class="space-y-6">
      <div>
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
          Review & Create Lab
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          Review your lab configuration before creation
        </p>
      </div>

      <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Lab Configuration Summary
        </h4>
        <dl class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Name</dt>
            <dd class="text-sm text-gray-900 dark:text-white">
              {Map.get(@form_data, "name", "Not specified")}
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Domain</dt>
            <dd class="text-sm text-gray-900 dark:text-white">
              {Map.get(@form_data, "domain", "Not specified")}
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Model</dt>
            <dd class="text-sm text-gray-900 dark:text-white">
              {Map.get(@form_data, "model", "Not specified")}
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Priority</dt>
            <dd class="text-sm text-gray-900 dark:text-white">
              {Map.get(@form_data, "priority", "Not specified")}
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Resources</dt>
            <dd class="text-sm text-gray-900 dark:text-white">
              {Map.get(@form_data, "cpu_cores", "4")} cores, {Map.get(@form_data, "memory_gb", "8")} GB RAM
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Duration</dt>
            <dd class="text-sm text-gray-900 dark:text-white">
              {Map.get(@form_data, "duration", "Not specified")}
            </dd>
          </div>
        </dl>
      </div>

      <div class="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-700 rounded-lg p-4">
        <div class="flex">
          <div class="flex-shrink-0">
            <.icon name="hero-information-circle" class="h-5 w-5 text-blue-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-sm font-medium text-blue-800 dark:text-blue-300">
              Ready to Create Lab
            </h3>
            <div class="mt-2 text-sm text-blue-700 dark:text-blue-400">
              <p>
                Your lab environment will be provisioned with the specified resources and configuration.
                You can modify these settings later from the lab management interface.
              </p>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    available_models = [
      %{
        id: "transformer",
        name: "Transformer Architecture",
        icon: "🤖",
        description: "Advanced transformer-based cognitive model with attention mechanisms",
        capabilities: ["attention", "sequence", "nlp"]
      },
      %{
        id: "graph_neural",
        name: "Graph Neural Network",
        icon: "🕸️",
        description: "Graph-based reasoning model for complex relationship analysis",
        capabilities: ["graph", "reasoning", "relations"]
      },
      %{
        id: "multimodal",
        name: "Multimodal Fusion",
        icon: "🎭",
        description: "Multi-modal cognitive model combining text, vision, and audio",
        capabilities: ["vision", "audio", "text", "fusion"]
      },
      %{
        id: "reinforcement",
        name: "Reinforcement Learning",
        icon: "🎯",
        description: "Agent-based learning model with reward optimization",
        capabilities: ["rl", "agents", "optimization"]
      }
    ]

    assign(socket, :available_models, available_models)
  end
end
