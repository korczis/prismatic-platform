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
  alias PrismaticLabs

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
  def handle_event("create_lab", %{"lab" => lab_params_json}, socket) do
    lab_params = Jason.decode!(lab_params_json)
    
    # Map UI params to backend schema
    attrs = %{
      user_id: socket.assigns.current_user.id,
      lab_type: map_model_to_lab_type(lab_params["model"]),
      classification_level: "public",
      config: %{
        name: lab_params["name"],
        description: lab_params["description"],
        domain: lab_params["domain"],
        priority: lab_params["priority"],
        experiment_type: lab_params["experiment_type"],
        resources: %{
          cpu_cores: lab_params["cpu_cores"],
          memory_gb: lab_params["memory_gb"],
          storage: lab_params["storage"],
          duration: lab_params["duration"]
        },
        model_params: %{
          learning_rate: lab_params["learning_rate"],
          batch_size: lab_params["batch_size"]
        }
      }
    }

    case PrismaticLabs.create_session(attrs) do
      {:ok, session} ->
        socket =
          socket
          |> put_flash(:success, "Lab created successfully")
          |> push_navigate(to: "/labs/#{session.id}")

        {:noreply, socket}

      {:error, reason} ->
        # Handle error
        socket = put_flash(socket, :error, "Failed to create lab: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_creation", _params, socket) do
    {:noreply, push_navigate(socket, to: "/labs")}
  end

  defp map_model_to_lab_type("reinforcement"), do: "playbook"
  defp map_model_to_lab_type("lean_prover"), do: "lean4"
  defp map_model_to_lab_type("smalltalk"), do: "smalltalk"
  defp map_model_to_lab_type(_), do: "blackboard"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900" data-test="labs-new-live">
      <!-- Page Header -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div class="flex items-center">
            <.link
              navigate="/labs"
              class="mr-4 p-2 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 transition-colors"
            >
              <.icon name="hero-arrow-left" class="w-5 h-5" />
            </.link>
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                Create New Concept Lab
              </h1>
              <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                Set up your experimental cognitive model development environment
              </p>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Progress Indicator -->
      <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-4">
            <div class="flex items-center space-x-3">
              <%= for step_num <- 1..@total_steps do %>
                <div class="flex items-center">
                  <div class={[
                    "w-10 h-10 rounded-full flex items-center justify-center font-semibold text-sm transition-colors",
                    cond do
                      step_num < @step -> "bg-blue-600 text-white"
                      step_num == @step -> "bg-blue-600 text-white ring-4 ring-blue-100 dark:ring-blue-900/50"
                      true -> "bg-gray-200 dark:bg-gray-700 text-gray-600 dark:text-gray-400"
                    end
                  ]}>
                    <%= if step_num < @step do %>
                      <.icon name="hero-check" class="w-5 h-5" />
                    <% else %>
                      {step_num}
                    <% end %>
                  </div>
                  <%= if step_num < @total_steps do %>
                    <div class={[
                      "w-12 sm:w-20 h-1 mx-2 rounded-full transition-colors",
                      if(step_num < @step,
                        do: "bg-blue-600",
                        else: "bg-gray-200 dark:bg-gray-700"
                      )
                    ]} />
                  <% end %>
                </div>
              <% end %>
            </div>
            <span class="text-sm font-medium text-gray-600 dark:text-gray-400 hidden sm:block">
              Step {@step} of {@total_steps}
            </span>
          </div>
          <div class="flex justify-between text-xs text-gray-500 dark:text-gray-400 mt-2">
            <span class="w-10 text-center">Info</span>
            <span class="w-10 text-center">Model</span>
            <span class="w-10 text-center">Config</span>
            <span class="w-10 text-center">Review</span>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-md border border-gray-200 dark:border-gray-700 overflow-hidden">
          <div class="p-6 sm:p-8">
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
          </div>
          
    <!-- Navigation Buttons -->
          <div class="flex items-center justify-between px-6 sm:px-8 py-4 bg-gray-50 dark:bg-gray-900/50 border-t border-gray-200 dark:border-gray-700">
            <div>
              <%= if @step > 1 do %>
                <button
                  phx-click="prev_step"
                  class="text-gray-900 bg-white border border-gray-300 focus:outline-none hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700 inline-flex items-center"
                >
                  <.icon name="hero-arrow-left" class="w-4 h-4 mr-2" /> Previous
                </button>
              <% else %>
                <button
                  phx-click="cancel_creation"
                  class="text-gray-900 bg-white border border-gray-300 focus:outline-none hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700 inline-flex items-center"
                >
                  <.icon name="hero-x-mark" class="w-4 h-4 mr-2" /> Cancel
                </button>
              <% end %>
            </div>
            <div>
              <%= if @step < @total_steps do %>
                <button
                  phx-click="next_step"
                  class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800 inline-flex items-center"
                >
                  Next <.icon name="hero-arrow-right" class="w-4 h-4 ml-2" />
                </button>
              <% else %>
                <button
                  phx-click="create_lab"
                  phx-value-lab={Jason.encode!(@form_data)}
                  class="text-white bg-green-600 hover:bg-green-700 focus:ring-4 focus:ring-green-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-green-600 dark:hover:bg-green-700 focus:outline-none dark:focus:ring-green-800 inline-flex items-center"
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
      <div class="border-b border-gray-200 dark:border-gray-700 pb-4">
        <h3 class="text-xl font-semibold text-gray-900 dark:text-white">
          Basic Lab Information
        </h3>
        <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
          Provide the essential details about your experimental lab
        </p>
      </div>

      <div class="space-y-5">
        <div>
          <label class="block text-sm font-medium text-gray-900 dark:text-white mb-2">
            Lab Name <span class="text-red-500">*</span>
          </label>
          <input
            type="text"
            phx-change="update_form"
            phx-value-field="name"
            value={Map.get(@form_data, "name", "")}
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-3 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
            placeholder="e.g., Advanced OSINT Cognitive Model"
          />
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-900 dark:text-white mb-2">
            Description
          </label>
          <textarea
            phx-change="update_form"
            phx-value-field="description"
            rows="4"
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-3 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
            placeholder="Describe the purpose and goals of this experimental lab"
          >{Map.get(@form_data, "description", "")}</textarea>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 gap-5">
          <div>
            <label class="block text-sm font-medium text-gray-900 dark:text-white mb-2">
              Research Domain <span class="text-red-500">*</span>
            </label>
            <select
              phx-change="update_form"
              phx-value-field="domain"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-3 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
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
            <label class="block text-sm font-medium text-gray-900 dark:text-white mb-2">
              Priority Level
            </label>
            <select
              phx-change="update_form"
              phx-value-field="priority"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-3 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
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
    </div>
    """
  end

  defp step_cognitive_model(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="border-b border-gray-200 dark:border-gray-700 pb-4">
        <h3 class="text-xl font-semibold text-gray-900 dark:text-white">
          Cognitive Model Configuration
        </h3>
        <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
          Select and configure the cognitive models for your experiments
        </p>
      </div>

      <div class="space-y-6">
        <div>
          <label class="block text-sm font-medium text-gray-900 dark:text-white mb-4">
            Base Cognitive Architecture <span class="text-red-500">*</span>
          </label>
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <%= for model <- @available_models do %>
              <div
                class={[
                  "relative border-2 rounded-xl p-5 cursor-pointer transition-all duration-200 hover:shadow-md",
                  if(Map.get(@form_data, "model") == model.id,
                    do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20 ring-2 ring-blue-500/20",
                    else:
                      "border-gray-200 dark:border-gray-700 hover:border-gray-300 dark:hover:border-gray-600 bg-white dark:bg-gray-800"
                  )
                ]}
                phx-click="update_form"
                phx-value-field="model"
                phx-value-value={model.id}
              >
                <%= if Map.get(@form_data, "model") == model.id do %>
                  <div class="absolute top-3 right-3">
                    <div class="w-6 h-6 rounded-full bg-blue-600 flex items-center justify-center">
                      <.icon name="hero-check" class="w-4 h-4 text-white" />
                    </div>
                  </div>
                <% end %>
                <div class="flex items-center mb-3">
                  <span class="text-3xl mr-3">{model.icon}</span>
                  <h4 class="text-base font-semibold text-gray-900 dark:text-white">
                    {model.name}
                  </h4>
                </div>
                <p class="text-sm text-gray-600 dark:text-gray-400 mb-3">
                  {model.description}
                </p>
                <div class="flex flex-wrap gap-2">
                  <%= for capability <- model.capabilities do %>
                    <span class="bg-gray-100 text-gray-800 text-xs font-medium px-2.5 py-0.5 rounded-full dark:bg-gray-700 dark:text-gray-300">
                      {capability}
                    </span>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-900 dark:text-white mb-4">
            Model Parameters
          </label>
          <div class="grid grid-cols-1 md:grid-cols-2 gap-5 p-5 bg-gray-50 dark:bg-gray-900/50 rounded-xl border border-gray-200 dark:border-gray-700">
            <div>
              <label class="block text-xs font-medium text-gray-600 dark:text-gray-400 mb-1.5">
                Learning Rate
              </label>
              <input
                type="number"
                phx-change="update_form"
                phx-value-field="learning_rate"
                value={Map.get(@form_data, "learning_rate", "0.001")}
                step="0.001"
                min="0"
                max="1"
                class="bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-800 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
              />
            </div>
            <div>
              <label class="block text-xs font-medium text-gray-600 dark:text-gray-400 mb-1.5">
                Batch Size
              </label>
              <input
                type="number"
                phx-change="update_form"
                phx-value-field="batch_size"
                value={Map.get(@form_data, "batch_size", "32")}
                min="1"
                max="1024"
                class="bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-800 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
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
      <div class="border-b border-gray-200 dark:border-gray-700 pb-4">
        <h3 class="text-xl font-semibold text-gray-900 dark:text-white">
          Experiment Configuration
        </h3>
        <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
          Configure experimental parameters and resource allocation
        </p>
      </div>

      <div class="space-y-5">
        <div>
          <label class="block text-sm font-medium text-gray-900 dark:text-white mb-2">
            Experiment Type <span class="text-red-500">*</span>
          </label>
          <select
            phx-change="update_form"
            phx-value-field="experiment_type"
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-3 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
          >
            <option value="">Select experiment type</option>
            <option value="training" selected={Map.get(@form_data, "experiment_type") == "training"}>
              Model Training
            </option>
            <option value="evaluation" selected={Map.get(@form_data, "experiment_type") == "evaluation"}>
              Model Evaluation
            </option>
            <option value="comparison" selected={Map.get(@form_data, "experiment_type") == "comparison"}>
              Model Comparison
            </option>
            <option value="optimization" selected={Map.get(@form_data, "experiment_type") == "optimization"}>
              Hyperparameter Optimization
            </option>
          </select>
        </div>

        <div>
          <label class="block text-sm font-medium text-gray-900 dark:text-white mb-4">
            Resource Allocation
          </label>
          <div class="grid grid-cols-1 md:grid-cols-2 gap-5 p-5 bg-gray-50 dark:bg-gray-900/50 rounded-xl border border-gray-200 dark:border-gray-700">
            <div>
              <label class="block text-xs font-medium text-gray-600 dark:text-gray-400 mb-1.5">
                CPU Cores
              </label>
              <input
                type="number"
                phx-change="update_form"
                phx-value-field="cpu_cores"
                value={Map.get(@form_data, "cpu_cores", "4")}
                min="1"
                max="32"
                class="bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-800 dark:border-gray-600 dark:text-white"
              />
            </div>
            <div>
              <label class="block text-xs font-medium text-gray-600 dark:text-gray-400 mb-1.5">
                Memory (GB)
              </label>
              <input
                type="number"
                phx-change="update_form"
                phx-value-field="memory_gb"
                value={Map.get(@form_data, "memory_gb", "8")}
                min="1"
                max="128"
                class="bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-800 dark:border-gray-600 dark:text-white"
              />
            </div>
          </div>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 gap-5">
          <div>
            <label class="block text-sm font-medium text-gray-900 dark:text-white mb-2">
              Storage Requirements
            </label>
            <select
              phx-change="update_form"
              phx-value-field="storage"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-3 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            >
              <option value="1gb" selected={Map.get(@form_data, "storage") == "1gb"}>1 GB</option>
              <option value="5gb" selected={Map.get(@form_data, "storage") == "5gb"}>5 GB</option>
              <option value="10gb" selected={Map.get(@form_data, "storage") == "10gb"}>10 GB</option>
              <option value="50gb" selected={Map.get(@form_data, "storage") == "50gb"}>50 GB</option>
              <option value="100gb" selected={Map.get(@form_data, "storage") == "100gb"}>100 GB</option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-900 dark:text-white mb-2">
              Expected Duration
            </label>
            <select
              phx-change="update_form"
              phx-value-field="duration"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-3 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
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
    </div>
    """
  end

  defp step_review_create(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="border-b border-gray-200 dark:border-gray-700 pb-4">
        <h3 class="text-xl font-semibold text-gray-900 dark:text-white">
          Review & Create Lab
        </h3>
        <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
          Review your lab configuration before creation
        </p>
      </div>

      <div class="bg-gray-50 dark:bg-gray-900/50 rounded-xl border border-gray-200 dark:border-gray-700 overflow-hidden">
        <div class="px-5 py-4 bg-gray-100 dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-semibold text-gray-900 dark:text-white">
            Lab Configuration Summary
          </h4>
        </div>
        <div class="p-5">
          <dl class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <.review_item label="Lab Name" value={Map.get(@form_data, "name", "Not specified")} />
            <.review_item label="Research Domain" value={format_domain(Map.get(@form_data, "domain", "Not specified"))} />
            <.review_item label="Cognitive Model" value={format_model(Map.get(@form_data, "model", "Not specified"))} />
            <.review_item label="Priority" value={format_priority(Map.get(@form_data, "priority", "Not specified"))} />
            <.review_item
              label="Experiment Type"
              value={format_experiment_type(Map.get(@form_data, "experiment_type", "Not specified"))}
            />
            <.review_item label="Duration" value={format_duration(Map.get(@form_data, "duration", "Not specified"))} />
            <.review_item label="CPU Cores" value={Map.get(@form_data, "cpu_cores", "4")} />
            <.review_item label="Memory" value={"#{Map.get(@form_data, "memory_gb", "8")} GB"} />
          </dl>
        </div>
      </div>

      <div class="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-xl p-5">
        <div class="flex">
          <div class="flex-shrink-0">
            <.icon name="hero-information-circle" class="h-5 w-5 text-blue-500" />
          </div>
          <div class="ml-3">
            <h3 class="text-sm font-semibold text-blue-800 dark:text-blue-300">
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

  defp review_item(assigns) do
    ~H"""
    <div class="flex flex-col">
      <dt class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
        {@label}
      </dt>
      <dd class="mt-1 text-sm font-medium text-gray-900 dark:text-white">
        {@value}
      </dd>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    available_models = [
      %{
        id: "transformer",
        name: "Transformer Architecture",
        icon: "Brain",
        description: "Advanced transformer-based cognitive model with attention mechanisms",
        capabilities: ["attention", "sequence", "nlp"]
      },
      %{
        id: "graph_neural",
        name: "Graph Neural Network",
        icon: "Network",
        description: "Graph-based reasoning model for complex relationship analysis",
        capabilities: ["graph", "reasoning", "relations"]
      },
      %{
        id: "multimodal",
        name: "Multimodal Fusion",
        icon: "Layers",
        description: "Multi-modal cognitive model combining text, vision, and audio",
        capabilities: ["vision", "audio", "text", "fusion"]
      },
      %{
        id: "reinforcement",
        name: "Reinforcement Learning",
        icon: "Target",
        description: "Agent-based learning model with reward optimization",
        capabilities: ["rl", "agents", "optimization"]
      }
    ]

    assign(socket, :available_models, available_models)
  end

  defp format_domain(nil), do: "Not specified"
  defp format_domain(""), do: "Not specified"
  defp format_domain("osint"), do: "OSINT & Intelligence"
  defp format_domain("nlp"), do: "Natural Language Processing"
  defp format_domain("reasoning"), do: "Logical Reasoning"
  defp format_domain("multimodal"), do: "Multimodal AI"
  defp format_domain("agents"), do: "Agent Systems"
  defp format_domain(domain), do: String.capitalize(domain)

  defp format_model(nil), do: "Not specified"
  defp format_model(""), do: "Not specified"
  defp format_model("transformer"), do: "Transformer Architecture"
  defp format_model("graph_neural"), do: "Graph Neural Network"
  defp format_model("multimodal"), do: "Multimodal Fusion"
  defp format_model("reinforcement"), do: "Reinforcement Learning"
  defp format_model(model), do: String.capitalize(model)

  defp format_priority(nil), do: "Not specified"
  defp format_priority(""), do: "Not specified"
  defp format_priority(priority), do: String.capitalize(priority) <> " Priority"

  defp format_experiment_type(nil), do: "Not specified"
  defp format_experiment_type(""), do: "Not specified"
  defp format_experiment_type("training"), do: "Model Training"
  defp format_experiment_type("evaluation"), do: "Model Evaluation"
  defp format_experiment_type("comparison"), do: "Model Comparison"
  defp format_experiment_type("optimization"), do: "Hyperparameter Optimization"
  defp format_experiment_type(type), do: String.capitalize(type)

  defp format_duration(nil), do: "Not specified"
  defp format_duration(""), do: "Not specified"
  defp format_duration("1h"), do: "1 Hour"
  defp format_duration("4h"), do: "4 Hours"
  defp format_duration("1d"), do: "1 Day"
  defp format_duration("1w"), do: "1 Week"
  defp format_duration("1m"), do: "1 Month"
  defp format_duration(duration), do: duration
end
