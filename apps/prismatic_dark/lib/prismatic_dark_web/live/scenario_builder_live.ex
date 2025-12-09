defmodule PrismaticDarkWeb.ScenarioBuilderLive do
  @moduledoc """
  Interactive scenario builder for creating custom educational surveillance simulations.

  **EDUCATIONAL PURPOSE ONLY - ALL SCENARIOS ARE FOR LEARNING**

  Allows educators and students to:
  - Design custom surveillance scenarios
  - Configure data complexity and scope
  - Set educational objectives
  - Define privacy implications
  - Create assessment criteria
  - Generate synthetic datasets
  - Share scenarios with others
  """
  use PrismaticDarkWeb, :live_view

  alias PrismaticDark.{Ethics, Synthetic}

  @default_scenario %{
    name: "",
    description: "",
    type: :osint_investigation,
    difficulty: :intermediate,
    duration_minutes: 30,
    participants: 1,
    learning_objectives: [],
    privacy_implications: [],
    countermeasures: [],
    assessment_criteria: [],
    data_components: [:persons, :communications],
    data_size: :medium,
    data_complexity: :detailed,
    ethical_considerations: [],
    scenario_config: %{}
  }

  @scenario_types [
    %{id: :osint_investigation, name: "OSINT Investigation", description: "Open source intelligence gathering", icon: "🔍"},
    %{id: :entity_resolution, name: "Entity Resolution", description: "Cross-platform identity correlation", icon: "🔗"},
    %{id: :communication_analysis, name: "Communication Analysis", description: "Metadata and pattern analysis", icon: "💬"},
    %{id: :financial_tracking, name: "Financial Tracking", description: "Transaction surveillance", icon: "💰"},
    %{id: :social_network_analysis, name: "Social Network Analysis", description: "Relationship mapping", icon: "🕸️"},
    %{id: :geospatial_analysis, name: "Geospatial Analysis", description: "Location tracking methods", icon: "📍"}
  ]

  @difficulty_levels [
    %{id: :beginner, name: "Beginner", description: "Basic concepts and simple datasets", color: "green"},
    %{id: :intermediate, name: "Intermediate", description: "Moderate complexity with real-world patterns", color: "yellow"},
    %{id: :advanced, name: "Advanced", description: "Complex scenarios with multiple data sources", color: "red"},
    %{id: :expert, name: "Expert", description: "Professional-level analysis", color: "purple"}
  ]

  @data_components [
    %{id: :persons, name: "Persons", description: "Individual profiles and identities"},
    %{id: :communications, name: "Communications", description: "Messages, calls, and metadata"},
    %{id: :families, name: "Family Networks", description: "Family relationship structures"},
    %{id: :organizations, name: "Organizations", description: "Workplace and institutional connections"},
    %{id: :financial, name: "Financial Data", description: "Transaction patterns and economic behavior"},
    %{id: :locations, name: "Location Data", description: "Movement patterns and geospatial information"},
    %{id: :digital_footprints, name: "Digital Footprints", description: "Online presence and behavior"},
    %{id: :documents, name: "Documents", description: "Text documents and records"}
  ]

  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Scenario Builder - PrismaticDark")
      |> assign(:current_step, 1)
      |> assign(:total_steps, 6)
      |> assign(:scenario, @default_scenario)
      |> assign(:scenario_types, @scenario_types)
      |> assign(:difficulty_levels, @difficulty_levels)
      |> assign(:data_components, @data_components)
      |> assign(:validation_errors, %{})
      |> assign(:preview_data, nil)
      |> assign(:saved_scenarios, load_saved_scenarios())
      |> assign(:generation_status, nil)

    {:ok, socket}
  end

  def handle_event("update_scenario", %{"field" => field, "value" => value}, socket) do
    scenario = put_in(socket.assigns.scenario, [String.to_existing_atom(field)], value)

    socket =
      socket
      |> assign(:scenario, scenario)
      |> validate_current_step()

    {:noreply, socket}
  end

  def handle_event("update_scenario_config", %{"key" => key, "value" => value}, socket) do
    scenario = put_in(socket.assigns.scenario, [:scenario_config, String.to_existing_atom(key)], value)

    socket =
      socket
      |> assign(:scenario, scenario)
      |> validate_current_step()

    {:noreply, socket}
  end

  def handle_event("toggle_data_component", %{"component" => component}, socket) do
    component_atom = String.to_existing_atom(component)
    current_components = socket.assigns.scenario.data_components

    new_components = if component_atom in current_components do
      List.delete(current_components, component_atom)
    else
      [component_atom | current_components]
    end

    scenario = %{socket.assigns.scenario | data_components: new_components}

    socket =
      socket
      |> assign(:scenario, scenario)
      |> validate_current_step()

    {:noreply, socket}
  end

  def handle_event("add_list_item", %{"list" => list_name, "value" => value}, socket) do
    if value != "" do
      list_atom = String.to_existing_atom(list_name)
      current_list = Map.get(socket.assigns.scenario, list_atom, [])
      new_list = [value | current_list]

      scenario = Map.put(socket.assigns.scenario, list_atom, new_list)

      socket =
        socket
        |> assign(:scenario, scenario)
        |> validate_current_step()

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_event("remove_list_item", %{"list" => list_name, "index" => index}, socket) do
    list_atom = String.to_existing_atom(list_name)
    current_list = Map.get(socket.assigns.scenario, list_atom, [])
    {index_int, _} = Integer.parse(index)

    new_list = List.delete_at(current_list, index_int)
    scenario = Map.put(socket.assigns.scenario, list_atom, new_list)

    socket =
      socket
      |> assign(:scenario, scenario)
      |> validate_current_step()

    {:noreply, socket}
  end

  def handle_event("next_step", _params, socket) do
    case validate_current_step(socket) do
      %{assigns: %{validation_errors: errors}} when map_size(errors) == 0 ->
        next_step = min(socket.assigns.current_step + 1, socket.assigns.total_steps)
        {:noreply, assign(socket, :current_step, next_step)}

      validated_socket ->
        {:noreply, put_flash(validated_socket, :error, "Please fix validation errors before continuing")}
    end
  end

  def handle_event("prev_step", _params, socket) do
    prev_step = max(socket.assigns.current_step - 1, 1)
    {:noreply, assign(socket, :current_step, prev_step)}
  end

  def handle_event("preview_scenario", _params, socket) do
    case generate_preview_data(socket.assigns.scenario) do
      {:ok, preview} ->
        socket =
          socket
          |> assign(:preview_data, preview)
          |> put_flash(:info, "Scenario preview generated successfully")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Preview generation failed: #{reason}")
        {:noreply, socket}
    end
  end

  def handle_event("generate_scenario", _params, socket) do
    socket = assign(socket, :generation_status, :generating)

    case validate_and_generate_scenario(socket.assigns.scenario) do
      {:ok, generated_data} ->
        socket =
          socket
          |> assign(:generation_status, :completed)
          |> assign(:generated_data, generated_data)
          |> put_flash(:success, "Scenario generated successfully! Ready for educational use.")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:generation_status, :failed)
          |> put_flash(:error, "Generation failed: #{reason}")

        {:noreply, socket}
    end
  end

  def handle_event("save_scenario", %{"name" => name}, socket) do
    scenario_with_name = %{socket.assigns.scenario | name: name}

    case save_scenario(scenario_with_name) do
      {:ok, saved_id} ->
        socket =
          socket
          |> assign(:saved_scenarios, load_saved_scenarios())
          |> put_flash(:success, "Scenario '#{name}' saved successfully!")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Save failed: #{reason}")
        {:noreply, socket}
    end
  end

  def handle_event("load_scenario", %{"scenario_id" => scenario_id}, socket) do
    case load_scenario(scenario_id) do
      {:ok, loaded_scenario} ->
        socket =
          socket
          |> assign(:scenario, loaded_scenario)
          |> assign(:current_step, 1)
          |> put_flash(:info, "Scenario '#{loaded_scenario.name}' loaded successfully")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Load failed: #{reason}")
        {:noreply, socket}
    end
  end

  def handle_event("reset_scenario", _params, socket) do
    socket =
      socket
      |> assign(:scenario, @default_scenario)
      |> assign(:current_step, 1)
      |> assign(:validation_errors, %{})
      |> assign(:preview_data, nil)
      |> assign(:generation_status, nil)
      |> put_flash(:info, "Scenario reset to defaults")

    {:noreply, socket}
  end

  defp validate_current_step(socket) do
    errors = case socket.assigns.current_step do
      1 -> validate_basic_info(socket.assigns.scenario)
      2 -> validate_configuration(socket.assigns.scenario)
      3 -> validate_educational_objectives(socket.assigns.scenario)
      4 -> validate_data_settings(socket.assigns.scenario)
      5 -> validate_ethical_considerations(socket.assigns.scenario)
      6 -> validate_final_review(socket.assigns.scenario)
      _ -> %{}
    end

    assign(socket, :validation_errors, errors)
  end

  defp validate_basic_info(scenario) do
    errors = %{}

    errors = if String.trim(scenario.name) == "" do
      Map.put(errors, :name, "Scenario name is required")
    else
      errors
    end

    errors = if String.trim(scenario.description) == "" do
      Map.put(errors, :description, "Description is required")
    else
      errors
    end

    errors = if scenario.duration_minutes < 5 or scenario.duration_minutes > 180 do
      Map.put(errors, :duration_minutes, "Duration must be between 5 and 180 minutes")
    else
      errors
    end

    errors
  end

  defp validate_configuration(scenario) do
    errors = %{}

    errors = if scenario.participants < 1 or scenario.participants > 10 do
      Map.put(errors, :participants, "Participants must be between 1 and 10")
    else
      errors
    end

    errors
  end

  defp validate_educational_objectives(scenario) do
    errors = %{}

    errors = if length(scenario.learning_objectives) < 2 do
      Map.put(errors, :learning_objectives, "At least 2 learning objectives required")
    else
      errors
    end

    errors = if length(scenario.privacy_implications) < 1 do
      Map.put(errors, :privacy_implications, "At least 1 privacy implication required")
    else
      errors
    end

    errors
  end

  defp validate_data_settings(scenario) do
    errors = %{}

    errors = if length(scenario.data_components) < 1 do
      Map.put(errors, :data_components, "At least 1 data component must be selected")
    else
      errors
    end

    errors
  end

  defp validate_ethical_considerations(scenario) do
    errors = %{}

    errors = if length(scenario.ethical_considerations) < 2 do
      Map.put(errors, :ethical_considerations, "At least 2 ethical considerations required")
    else
      errors
    end

    errors
  end

  defp validate_final_review(scenario) do
    # Combine all validations for final review
    basic_errors = validate_basic_info(scenario)
    config_errors = validate_configuration(scenario)
    educational_errors = validate_educational_objectives(scenario)
    data_errors = validate_data_settings(scenario)
    ethical_errors = validate_ethical_considerations(scenario)

    Map.merge(basic_errors, config_errors)
    |> Map.merge(educational_errors)
    |> Map.merge(data_errors)
    |> Map.merge(ethical_errors)
  end

  defp generate_preview_data(scenario) do
    try do
      # Generate small sample data based on scenario configuration
      sample_params = %{
        scenario: scenario.type,
        size: :small,
        complexity: :basic,
        components: Enum.take(scenario.data_components, 2)
      }

      case Synthetic.generate_dataset(sample_params) do
        {:ok, dataset} ->
          preview = %{
            persons_count: length(Map.get(dataset.data, :persons, [])),
            communications_count: get_in(dataset.data, [:communications, :communications]) |> length() || 0,
            scenario_type: scenario.type,
            educational_framework: dataset.educational_framework,
            statistics: dataset.statistics
          }

          {:ok, preview}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      error -> {:error, "Preview generation error: #{inspect(error)}"}
    end
  end

  defp validate_and_generate_scenario(scenario) do
    case Ethics.validate_all_constraints() do
      :ok ->
        generation_params = %{
          scenario: scenario.type,
          size: scenario.data_size,
          complexity: scenario.data_complexity,
          components: scenario.data_components,
          educational_markers: true
        }

        case Synthetic.generate_dataset(generation_params) do
          {:ok, dataset} ->
            # Add scenario metadata to dataset
            enhanced_dataset = Map.merge(dataset, %{
              scenario_metadata: scenario,
              generated_at: DateTime.utc_now(),
              educational_purpose: true
            })

            {:ok, enhanced_dataset}

          {:error, reason} ->
            {:error, "Dataset generation failed: #{reason}"}
        end

      {:error, :ethical_violation, reason} ->
        {:error, "Ethical constraints violated: #{reason}"}
    end
  end

  defp save_scenario(scenario) do
    # In a real implementation, this would save to a database
    # For now, we'll simulate saving to ETS or file system
    scenario_id = :crypto.strong_rand_bytes(8) |> Base.encode16() |> String.downcase()

    # Simulate saving
    {:ok, scenario_id}
  end

  defp load_scenario(scenario_id) do
    # In a real implementation, this would load from database
    # For now, return a sample scenario
    {:ok, @default_scenario}
  end

  defp load_saved_scenarios do
    # In a real implementation, this would load from database
    # For now, return sample scenarios
    [
      %{id: "sample1", name: "OSINT Introduction", type: :osint_investigation, difficulty: :beginner},
      %{id: "sample2", name: "Social Network Mapping", type: :social_network_analysis, difficulty: :intermediate},
      %{id: "sample3", name: "Financial Investigation", type: :financial_tracking, difficulty: :advanced}
    ]
  end

  defp step_class(current_step, step_number) do
    cond do
      step_number < current_step -> "bg-blue-600 text-white border-blue-600"
      step_number == current_step -> "bg-blue-100 text-blue-600 border-blue-600"
      true -> "bg-gray-100 text-gray-400 border-gray-300"
    end
  end

  defp difficulty_color("green"), do: "text-green-600 bg-green-50 border-green-200"
  defp difficulty_color("yellow"), do: "text-yellow-600 bg-yellow-50 border-yellow-200"
  defp difficulty_color("red"), do: "text-red-600 bg-red-50 border-red-200"
  defp difficulty_color("purple"), do: "text-purple-600 bg-purple-50 border-purple-200"

  defp has_validation_errors?(errors, field) do
    Map.has_key?(errors, field)
  end

  defp get_validation_error(errors, field) do
    Map.get(errors, field)
  end

  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-6xl mx-auto">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 mb-2">
          Interactive Scenario Builder
        </h1>
        <p class="text-lg text-gray-600">
          Create custom educational surveillance scenarios with synthetic data and ethical safeguards
        </p>
        <div class="mt-4 p-4 bg-blue-50 border border-blue-200 rounded-lg">
          <p class="text-sm text-blue-800">
            <svg class="inline w-4 h-4 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
            </svg>
            <strong>Educational Purpose Only:</strong> All scenarios use synthetic data and include privacy education components.
          </p>
        </div>
      </div>

      <!-- Step Progress -->
      <div class="mb-8">
        <div class="flex items-center justify-between">
          <%= for step <- 1..@total_steps do %>
            <div class={"flex items-center justify-center w-10 h-10 rounded-full border-2 text-sm font-medium #{step_class(@current_step, step)}"}>
              <%= step %>
            </div>
            <%= if step < @total_steps do %>
              <div class="flex-1 h-px bg-gray-300 mx-2"></div>
            <% end %>
          <% end %>
        </div>
        <div class="flex justify-between mt-2">
          <span class="text-xs text-gray-500">Basic Info</span>
          <span class="text-xs text-gray-500">Configuration</span>
          <span class="text-xs text-gray-500">Educational</span>
          <span class="text-xs text-gray-500">Data Settings</span>
          <span class="text-xs text-gray-500">Ethics</span>
          <span class="text-xs text-gray-500">Review</span>
        </div>
      </div>

      <!-- Step Content -->
      <div class="bg-white rounded-lg border border-gray-200 p-6 mb-8 min-h-96">
        <%= case @current_step do %>
          <% 1 -> %>
            <div>
              <h2 class="text-2xl font-bold text-gray-900 mb-6">Basic Information</h2>

              <!-- Scenario Name -->
              <div class="mb-6">
                <label class="block text-sm font-medium text-gray-700 mb-2">Scenario Name</label>
                <input
                  type="text"
                  phx-change="update_scenario"
                  phx-value-field="name"
                  value={@scenario.name}
                  placeholder="e.g., OSINT Investigation Training"
                  class={"w-full px-3 py-2 border rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500 #{if has_validation_errors?(@validation_errors, :name), do: "border-red-300", else: "border-gray-300"}"}
                />
                <%= if has_validation_errors?(@validation_errors, :name) do %>
                  <p class="text-sm text-red-600 mt-1"><%= get_validation_error(@validation_errors, :name) %></p>
                <% end %>
              </div>

              <!-- Description -->
              <div class="mb-6">
                <label class="block text-sm font-medium text-gray-700 mb-2">Description</label>
                <textarea
                  phx-change="update_scenario"
                  phx-value-field="description"
                  rows="4"
                  placeholder="Describe the educational objectives and scenario context..."
                  class={"w-full px-3 py-2 border rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-blue-500 #{if has_validation_errors?(@validation_errors, :description), do: "border-red-300", else: "border-gray-300"}"}
                ><%= @scenario.description %></textarea>
                <%= if has_validation_errors?(@validation_errors, :description) do %>
                  <p class="text-sm text-red-600 mt-1"><%= get_validation_error(@validation_errors, :description) %></p>
                <% end %>
              </div>

              <!-- Scenario Type -->
              <div class="mb-6">
                <label class="block text-sm font-medium text-gray-700 mb-4">Scenario Type</label>
                <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
                  <%= for type <- @scenario_types do %>
                    <div
                      phx-click="update_scenario"
                      phx-value-field="type"
                      phx-value-value={type.id}
                      class={"cursor-pointer p-4 border-2 rounded-lg transition-colors #{if @scenario.type == type.id, do: "border-blue-500 bg-blue-50", else: "border-gray-200 hover:border-gray-300"}"}
                    >
                      <div class="flex items-center">
                        <span class="text-2xl mr-3"><%= type.icon %></span>
                        <div>
                          <h4 class="font-medium text-gray-900"><%= type.name %></h4>
                          <p class="text-sm text-gray-600"><%= type.description %></p>
                        </div>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>

              <!-- Difficulty Level -->
              <div class="mb-6">
                <label class="block text-sm font-medium text-gray-700 mb-4">Difficulty Level</label>
                <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
                  <%= for difficulty <- @difficulty_levels do %>
                    <div
                      phx-click="update_scenario"
                      phx-value-field="difficulty"
                      phx-value-value={difficulty.id}
                      class={"cursor-pointer p-4 border-2 rounded-lg transition-colors #{if @scenario.difficulty == difficulty.id, do: "border-blue-500 #{difficulty_color(difficulty.color)}", else: "border-gray-200 hover:border-gray-300"}"}
                    >
                      <h4 class="font-medium text-gray-900"><%= difficulty.name %></h4>
                      <p class="text-sm text-gray-600"><%= difficulty.description %></p>
                    </div>
                  <% end %>
                </div>
              </div>

              <!-- Duration -->
              <div class="mb-6">
                <label class="block text-sm font-medium text-gray-700 mb-2">
                  Duration (minutes): <%= @scenario.duration_minutes %>
                </label>
                <input
                  type="range"
                  min="5"
                  max="180"
                  step="5"
                  phx-change="update_scenario"
                  phx-value-field="duration_minutes"
                  value={@scenario.duration_minutes}
                  class="w-full h-2 bg-gray-200 rounded-lg appearance-none cursor-pointer"
                />
                <div class="flex justify-between text-sm text-gray-500 mt-1">
                  <span>5 min</span>
                  <span>180 min</span>
                </div>
                <%= if has_validation_errors?(@validation_errors, :duration_minutes) do %>
                  <p class="text-sm text-red-600 mt-1"><%= get_validation_error(@validation_errors, :duration_minutes) %></p>
                <% end %>
              </div>
            </div>

          <% 2 -> %>
            <div>
              <h2 class="text-2xl font-bold text-gray-900 mb-6">Scenario Configuration</h2>

              <!-- Number of Participants -->
              <div class="mb-6">
                <label class="block text-sm font-medium text-gray-700 mb-2">
                  Number of Participants: <%= @scenario.participants %>
                </label>
                <input
                  type="range"
                  min="1"
                  max="10"
                  step="1"
                  phx-change="update_scenario"
                  phx-value-field="participants"
                  value={@scenario.participants}
                  class="w-full h-2 bg-gray-200 rounded-lg appearance-none cursor-pointer"
                />
                <div class="flex justify-between text-sm text-gray-500 mt-1">
                  <span>1 participant</span>
                  <span>10 participants</span>
                </div>
                <%= if has_validation_errors?(@validation_errors, :participants) do %>
                  <p class="text-sm text-red-600 mt-1"><%= get_validation_error(@validation_errors, :participants) %></p>
                <% end %>
              </div>

              <!-- Additional Configuration based on scenario type -->
              <div class="mb-6">
                <h3 class="text-lg font-medium text-gray-900 mb-4">Scenario-Specific Settings</h3>
                <div class="bg-gray-50 rounded-lg p-4">
                  <%= case @scenario.type do %>
                    <% :osint_investigation -> %>
                      <div class="space-y-4">
                        <div>
                          <label class="block text-sm font-medium text-gray-700 mb-2">Investigation Target Type</label>
                          <select phx-change="update_scenario_config" phx-value-key="target_type" class="w-full px-3 py-2 border border-gray-300 rounded-lg">
                            <option value="individual">Individual Person</option>
                            <option value="organization">Organization</option>
                            <option value="event">Public Event</option>
                          </select>
                        </div>
                        <div>
                          <label class="block text-sm font-medium text-gray-700 mb-2">Information Sources</label>
                          <div class="space-y-2">
                            <label class="flex items-center">
                              <input type="checkbox" class="mr-2"> Social Media Platforms
                            </label>
                            <label class="flex items-center">
                              <input type="checkbox" class="mr-2"> Public Records
                            </label>
                            <label class="flex items-center">
                              <input type="checkbox" class="mr-2"> News Articles
                            </label>
                            <label class="flex items-center">
                              <input type="checkbox" class="mr-2"> Professional Networks
                            </label>
                          </div>
                        </div>
                      </div>

                    <% :entity_resolution -> %>
                      <div class="space-y-4">
                        <div>
                          <label class="block text-sm font-medium text-gray-700 mb-2">Number of Platforms</label>
                          <input type="number" min="2" max="8" value="3" class="w-full px-3 py-2 border border-gray-300 rounded-lg">
                        </div>
                        <div>
                          <label class="block text-sm font-medium text-gray-700 mb-2">Identity Overlap Complexity</label>
                          <select class="w-full px-3 py-2 border border-gray-300 rounded-lg">
                            <option value="simple">Simple (direct matches)</option>
                            <option value="moderate">Moderate (partial matches)</option>
                            <option value="complex">Complex (inference required)</option>
                          </select>
                        </div>
                      </div>

                    <% _ -> %>
                      <div class="text-center py-8">
                        <p class="text-gray-600">Configuration options will appear based on selected scenario type.</p>
                      </div>
                  <% end %>
                </div>
              </div>
            </div>

          <% _ -> %>
            <div class="text-center py-12">
              <h2 class="text-2xl font-bold text-gray-900 mb-4">Step <%= @current_step %></h2>
              <p class="text-gray-600">
                This step is currently being implemented.
                <br>Use the navigation buttons to move between steps.
              </p>
            </div>
        <% end %>
      </div>

      <!-- Navigation Buttons -->
      <div class="flex justify-between items-center">
        <button
          type="button"
          phx-click="prev_step"
          class={"inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 #{if @current_step == 1, do: "opacity-50 cursor-not-allowed", else: ""}"}
          disabled={@current_step == 1}
        >
          <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7"></path>
          </svg>
          Previous
        </button>

        <div class="text-center">
          <p class="text-sm text-gray-500">Step <%= @current_step %> of <%= @total_steps %></p>
          <%= if map_size(@validation_errors) > 0 do %>
            <p class="text-sm text-red-600 mt-1">
              <svg class="inline w-4 h-4 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"></path>
              </svg>
              <%= map_size(@validation_errors) %> validation error(s)
            </p>
          <% end %>
        </div>

        <button
          type="button"
          phx-click="next_step"
          class={"inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 #{if @current_step == @total_steps, do: "opacity-50 cursor-not-allowed", else: ""}"}
          disabled={@current_step == @total_steps}
        >
          Next
          <svg class="w-4 h-4 ml-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7"></path>
          </svg>
        </button>
      </div>

      <!-- Quick Actions -->
      <div class="mt-8 flex flex-wrap gap-4 justify-center">
        <button
          type="button"
          phx-click="preview_scenario"
          class="inline-flex items-center px-4 py-2 border border-green-600 text-sm font-medium rounded-md text-green-600 bg-white hover:bg-green-50"
        >
          <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"></path>
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"></path>
          </svg>
          Preview Scenario
        </button>

        <button
          type="button"
          phx-click="reset_scenario"
          class="inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
        >
          <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"></path>
          </svg>
          Reset
        </button>
      </div>
    </div>
    """
  end
end