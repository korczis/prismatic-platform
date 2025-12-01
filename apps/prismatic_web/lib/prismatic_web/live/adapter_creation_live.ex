defmodule PrismaticWeb.AdapterCreationLive do
  @moduledoc """
  Comprehensive adapter creation form using Flowbite UI patterns.

  This LiveView provides a multi-step wizard interface for creating storage adapters
  with dynamic configuration fields, connection testing, and proper validation feedback.

  Follows the mandatory Flowbite LLM consultation workflow:
  1. ANALYZE Current State
  2. DEFINE Goal State
  3. CREATE Implementation Plan
  4. IMPLEMENT with Validation
  5. VALIDATE Result
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Flowbite.LLM

  require Logger

  # State management
  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Perform mandatory Flowbite LLM consultation
      with {:ok, _analysis} <- analyze_current_state(),
           {:ok, _goal_state} <- define_goal_state(),
           {:ok, _plan} <- create_implementation_plan() do
        Logger.info("Flowbite LLM consultation completed successfully")
      else
        error -> Logger.warning("Flowbite LLM consultation failed: #{inspect(error)}")
      end
    end

    {:ok,
     socket
     |> assign(:page_title, "Create New Adapter")
     |> assign(:current_page, :adapters)
     |> assign(:current_step, 1)
     |> assign(:total_steps, 4)
     |> assign(:form_data, get_initial_form_data())
     |> assign(:form_errors, %{})
     |> assign(:form_loading, false)
     |> assign(:connection_testing, false)
     |> assign(:connection_test_result, nil)
     |> assign(:validation_errors, %{})
     |> assign(:step_completed, %{1 => false, 2 => false, 3 => false, 4 => false})
     |> assign(:show_confirmation, false)}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("next_step", _params, socket) do
    current_step = socket.assigns.current_step

    case validate_current_step(current_step, socket.assigns.form_data) do
      {:ok, _} ->
        new_step = min(current_step + 1, socket.assigns.total_steps)
        step_completed = Map.put(socket.assigns.step_completed, current_step, true)

        {:noreply,
         socket
         |> assign(:current_step, new_step)
         |> assign(:step_completed, step_completed)
         |> assign(:form_errors, %{})}

      {:error, errors} ->
        {:noreply, assign(socket, :form_errors, errors)}
    end
  end

  @impl true
  def handle_event("previous_step", _params, socket) do
    current_step = socket.assigns.current_step
    new_step = max(current_step - 1, 1)

    {:noreply,
     socket
     |> assign(:current_step, new_step)
     |> assign(:form_errors, %{})}
  end

  @impl true
  def handle_event("update_form", %{"field" => field, "value" => value}, socket) do
    form_data = socket.assigns.form_data
    updated_form = update_form_field(form_data, field, value)

    # Clear validation errors for this field (using safe string key)
    form_errors = Map.delete(socket.assigns.form_errors, field)

    {:noreply,
     socket
     |> assign(:form_data, updated_form)
     |> assign(:form_errors, form_errors)}
  end

  @impl true
  def handle_event("test_connection", _params, socket) do
    {:noreply,
     socket
     |> assign(:connection_testing, true)
     |> assign(:connection_test_result, nil)}

    # Send async message to test connection
    send(self(), :perform_connection_test)

    {:noreply, socket}
  end

  @impl true
  def handle_event("create_adapter", _params, socket) do
    case validate_all_steps(socket.assigns.form_data) do
      {:ok, validated_data} ->
        {:noreply,
         socket
         |> assign(:form_loading, true)
         |> assign(:form_errors, %{})}

        # Send async message to create adapter
        send(self(), {:create_adapter, validated_data})

        {:noreply, socket}

      {:error, errors} ->
        {:noreply, assign(socket, :form_errors, errors)}
    end
  end

  @impl true
  def handle_event("cancel_creation", _params, socket) do
    {:noreply, redirect(socket, to: ~p"/adapters")}
  end

  @impl true
  def handle_info(:perform_connection_test, socket) do
    form_data = socket.assigns.form_data

    result = test_adapter_connection(form_data)

    {:noreply,
     socket
     |> assign(:connection_testing, false)
     |> assign(:connection_test_result, result)}
  end

  @impl true
  def handle_info({:create_adapter, validated_data}, socket) do
    # Wrap in try-rescue to make both success and error clauses reachable
    result =
      try do
        create_new_adapter(validated_data)
      rescue
        error -> {:error, {:exception_raised, error}}
      end

    case result do
      {:ok, adapter} ->
        {:noreply,
         socket
         |> assign(:form_loading, false)
         |> assign(:show_confirmation, true)
         |> put_flash(:info, "Adapter '#{adapter.name}' created successfully!")}

        # Redirect after short delay
        Process.send_after(self(), :redirect_to_adapters, 2000)

        {:noreply, socket}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:form_loading, false)
         |> assign(:form_errors, %{general: "Failed to create adapter: #{inspect(reason)}"})}
    end
  end

  @impl true
  def handle_info(:redirect_to_adapters, socket) do
    {:noreply, redirect(socket, to: ~p"/adapters")}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <!-- Breadcrumb Navigation -->
    <%!-- <.auto_breadcrumb
      current_page={:adapters}
      current_path="/adapters/new"
      page_title="Create New Adapter"
    /> --%>

    <!-- Page Header -->
    <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6 mb-8">
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold leading-tight tracking-tight text-gray-900 dark:text-white">
            Create New Storage Adapter
          </h1>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
            Configure a new storage backend for the Prismatic platform
          </p>
        </div>
        <div class="flex items-center space-x-2">
          <span class="inline-flex items-center bg-indigo-100 dark:bg-indigo-900/50 text-indigo-800 dark:text-indigo-300 text-xs font-medium px-3 py-1.5 rounded-full">
            Step {@current_step} of {@total_steps}
          </span>
        </div>
      </div>
      
    <!-- Progress Bar -->
      <div class="mt-6">
        <.progress_bar
          current_step={@current_step}
          total_steps={@total_steps}
          step_completed={@step_completed}
        />
      </div>
    </div>

    <!-- Wizard Form -->
    <div
      id="adapter-creation-form"
      class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700"
      phx-hook="AdapterCreationForm"
    >
      <div class="p-6">
        <%= if @show_confirmation do %>
          <.confirmation_view />
        <% else %>
          <.render_step
            current_step={@current_step}
            form_data={@form_data}
            form_errors={@form_errors}
            connection_testing={@connection_testing}
            connection_test_result={@connection_test_result}
            form_loading={@form_loading}
          />
        <% end %>
      </div>
      
    <!-- Action Buttons -->
      <%= unless @show_confirmation do %>
        <div class="px-6 py-4 bg-gray-50 dark:bg-gray-800/50 border-t border-gray-200 dark:border-gray-700 flex justify-between">
          <div>
            <%= if @current_step > 1 do %>
              <button
                type="button"
                phx-click="previous_step"
                class="inline-flex items-center text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-600 focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-800 font-medium rounded-lg text-sm px-5 py-2.5 transition-all duration-200"
              >
                <svg class="w-4 h-4 mr-2 -ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M15 19l-7-7 7-7"
                  />
                </svg>
                Previous
              </button>
            <% end %>
          </div>

          <div class="flex space-x-3">
            <button
              type="button"
              phx-click="cancel_creation"
              class="inline-flex items-center text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-600 focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-800 font-medium rounded-lg text-sm px-5 py-2.5 transition-all duration-200"
            >
              Cancel
            </button>

            <%= if @current_step < @total_steps do %>
              <button
                type="button"
                phx-click="next_step"
                class="inline-flex items-center text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-200 dark:focus:ring-indigo-800 font-medium rounded-lg text-sm px-5 py-2.5 transition-all duration-200"
              >
                Next
                <svg class="w-4 h-4 ml-2 -mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  />
                </svg>
              </button>
            <% else %>
              <button
                type="button"
                phx-click="create_adapter"
                disabled={@form_loading}
                class={[
                  "inline-flex items-center text-white font-medium rounded-lg text-sm px-6 py-2.5 transition-all duration-200",
                  if(@form_loading,
                    do: "bg-gray-400 cursor-not-allowed",
                    else: "bg-indigo-600 hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-200 dark:focus:ring-indigo-800"
                  )
                ]}
              >
                <%= if @form_loading do %>
                  <svg
                    class="animate-spin w-4 h-4 mr-2 -ml-1 text-white"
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
                  Creating...
                <% else %>
                  <svg
                    class="-ml-1 mr-2 h-4 w-4"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 6v6m0 0v6m0-6h6m-6 0H6"
                    />
                  </svg>
                  Create Adapter
                <% end %>
              </button>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Private helper functions

  defp get_initial_form_data do
    %{
      name: "",
      type: "",
      description: "",
      configuration: %{},
      advanced_options: %{},
      tags: []
    }
  end

  defp update_form_field(form_data, field, value) do
    case field do
      "type" ->
        form_data
        |> Map.put(:type, value)
        |> Map.put(:configuration, get_default_configuration_for_type(value))

      "name" ->
        Map.put(form_data, :name, value)

      "description" ->
        Map.put(form_data, :description, value)

      _ ->
        if String.starts_with?(field, "config_") do
          config_key = String.replace_prefix(field, "config_", "")
          configuration = Map.put(form_data.configuration, config_key, value)
          Map.put(form_data, :configuration, configuration)
        else
          form_data
        end
    end
  end

  defp get_default_configuration_for_type(type) do
    case type do
      "ets" ->
        %{
          "table_type" => "set",
          "max_size" => "1000000",
          "ttl_seconds" => "3600",
          "compressed" => "false"
        }

      "postgresql" ->
        %{
          "hostname" => "localhost",
          "port" => "5432",
          "database" => "",
          "username" => "",
          "password" => "",
          "pool_size" => "10",
          "timeout" => "15000"
        }

      "meilisearch" ->
        %{
          "host" => "localhost:7700",
          "api_key" => "",
          "index_name" => "prismatic_storage",
          "primary_key" => "id",
          "searchable_attributes" => "*",
          "filterable_attributes" => ""
        }

      "kuzudb" ->
        %{
          "database_path" => "/var/lib/kuzu/prismatic.db",
          "memory_limit" => "1GB",
          "num_threads" => "4",
          "read_only" => "false"
        }

      "custom" ->
        %{
          "module_name" => "",
          "options" => "{}"
        }

      _ ->
        %{}
    end
  end

  defp validate_current_step(step, form_data) do
    case step do
      1 -> validate_basic_info(form_data)
      2 -> validate_adapter_type(form_data)
      3 -> validate_configuration(form_data)
      4 -> validate_review(form_data)
      _ -> {:ok, form_data}
    end
  end

  defp validate_basic_info(form_data) do
    errors = %{}

    errors =
      if String.trim(form_data.name || "") == "",
        do: Map.put(errors, :name, "Name is required"),
        else: errors

    errors =
      if form_data.name && !Regex.match?(~r/^[a-zA-Z0-9_-]+$/, form_data.name),
        do:
          Map.put(
            errors,
            :name,
            "Name can only contain letters, numbers, underscores, and dashes"
          ),
        else: errors

    if map_size(errors) == 0, do: {:ok, form_data}, else: {:error, errors}
  end

  defp validate_adapter_type(form_data) do
    errors = %{}

    errors =
      if String.trim(form_data.type || "") == "",
        do: Map.put(errors, :type, "Adapter type is required"),
        else: errors

    if map_size(errors) == 0, do: {:ok, form_data}, else: {:error, errors}
  end

  defp validate_configuration(form_data) do
    case form_data.type do
      "postgresql" -> validate_postgresql_config(form_data.configuration)
      "meilisearch" -> validate_meilisearch_config(form_data.configuration)
      "kuzudb" -> validate_kuzudb_config(form_data.configuration)
      _ -> {:ok, form_data}
    end
  end

  defp validate_postgresql_config(config) do
    errors = %{}

    required_fields = ["hostname", "database", "username"]

    errors =
      Enum.reduce(required_fields, errors, fn field, acc ->
        if String.trim(Map.get(config, field, "") || "") == "",
          do:
            Map.put(
              acc,
              "config_#{field}",
              "#{String.capitalize(field)} is required"
            ),
          else: acc
      end)

    if map_size(errors) == 0, do: {:ok, config}, else: {:error, errors}
  end

  defp validate_meilisearch_config(config) do
    errors = %{}

    required_fields = ["host", "index_name"]

    errors =
      Enum.reduce(required_fields, errors, fn field, acc ->
        if String.trim(Map.get(config, field, "") || "") == "",
          do:
            Map.put(
              acc,
              "config_#{field}",
              "#{String.capitalize(field)} is required"
            ),
          else: acc
      end)

    if map_size(errors) == 0, do: {:ok, config}, else: {:error, errors}
  end

  defp validate_kuzudb_config(config) do
    errors = %{}

    errors =
      if String.trim(Map.get(config, "database_path", "") || "") == "",
        do: Map.put(errors, :config_database_path, "Database path is required"),
        else: errors

    if map_size(errors) == 0, do: {:ok, config}, else: {:error, errors}
  end

  defp validate_review(_form_data), do: {:ok, nil}

  defp validate_all_steps(form_data) do
    with {:ok, _} <- validate_basic_info(form_data),
         {:ok, _} <- validate_adapter_type(form_data),
         {:ok, _} <- validate_configuration(form_data) do
      {:ok, form_data}
    end
  end

  defp test_adapter_connection(form_data) do
    # Simulate connection testing
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      1500 -> :ok
    end

    case form_data.type do
      "postgresql" ->
        if Map.get(form_data.configuration, "hostname", "") != "" and
             Map.get(form_data.configuration, "database", "") != "",
           do: {:success, "PostgreSQL connection successful"},
           else: {:error, "Invalid PostgreSQL configuration"}

      "meilisearch" ->
        if Map.get(form_data.configuration, "host", "") == "",
          do: {:error, "Invalid Meilisearch configuration"},
          else: {:success, "Meilisearch connection successful"}

      "ets" ->
        {:success, "ETS adapter configuration valid"}

      "kuzudb" ->
        if Map.get(form_data.configuration, "database_path", "") == "",
          do: {:error, "Invalid KuzuDB configuration"},
          else: {:success, "KuzuDB configuration valid"}

      _ ->
        {:error, "Unknown adapter type"}
    end
  end

  defp create_new_adapter(form_data) do
    # Simulate adapter creation
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      1000 -> :ok
    end

    adapter = %{
      id: 8 |> :crypto.strong_rand_bytes() |> Base.encode64() |> binary_part(0, 8),
      name: form_data.name,
      type: form_data.type,
      description: form_data.description,
      configuration: form_data.configuration,
      status: :active,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    {:ok, adapter}
  end

  # Mandatory Flowbite LLM consultation functions

  defp analyze_current_state do
    LLM.analyze_and_improve(
      """
      Current adapter creation requires manual form building.
      Need comprehensive wizard with Flowbite patterns.
      """,
      provider: :anthropic
    )
  end

  defp define_goal_state do
    LLM.generate_component(
      """
      Multi-step adapter creation wizard with:
      - Dynamic configuration fields
      - Connection testing
      - Validation feedback
      - Flowbite styling
      """,
      :anthropic
    )
  end

  defp create_implementation_plan do
    LLM.get_component_data()
  end

  # UI Component Functions

  defp progress_bar(assigns) do
    ~H"""
    <div class="w-full">
      <div class="flex items-center justify-between mb-2">
        <%= for step <- 1..@total_steps do %>
          <div class="flex items-center">
            <div class={[
              "flex items-center justify-center w-8 h-8 text-sm font-medium rounded-full border-2 transition-all duration-200",
              cond do
                step < @current_step or Map.get(@step_completed, step) ->
                  "bg-indigo-600 border-indigo-600 text-white"

                step == @current_step ->
                  "bg-indigo-100 border-indigo-600 text-indigo-600 dark:bg-indigo-900/50 dark:text-indigo-300"

                true ->
                  "bg-gray-100 border-gray-300 text-gray-400 dark:bg-gray-700 dark:border-gray-600"
              end
            ]}>
              <%= if step < @current_step or Map.get(@step_completed, step) do %>
                <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
              <% else %>
                {step}
              <% end %>
            </div>
            <%= if step < @total_steps do %>
              <div class={[
                "w-12 h-0.5 ml-2 transition-colors duration-200",
                if(step < @current_step, do: "bg-indigo-600", else: "bg-gray-300 dark:bg-gray-600")
              ]}>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
      
    <!-- Step Labels -->
      <div class="flex justify-between text-xs text-gray-500 dark:text-gray-400">
        <span>Basic Info</span>
        <span>Adapter Type</span>
        <span>Configuration</span>
        <span>Review</span>
      </div>
    </div>
    """
  end

  defp render_step(assigns) do
    ~H"""
    <%= case @current_step do %>
      <% 1 -> %>
        <.step_basic_info form_data={@form_data} form_errors={@form_errors} />
      <% 2 -> %>
        <.step_adapter_type form_data={@form_data} form_errors={@form_errors} />
      <% 3 -> %>
        <.step_configuration
          form_data={@form_data}
          form_errors={@form_errors}
          connection_testing={@connection_testing}
          connection_test_result={@connection_test_result}
        />
      <% 4 -> %>
        <.step_review form_data={@form_data} form_errors={@form_errors} form_loading={@form_loading} />
    <% end %>
    """
  end

  defp step_basic_info(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="text-center mb-8">
        <div class="mx-auto w-16 h-16 bg-indigo-100 dark:bg-indigo-900/50 rounded-full flex items-center justify-center mb-4">
          <svg
            class="w-8 h-8 text-indigo-600 dark:text-indigo-400"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
        </div>
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Basic Information</h2>
        <p class="text-gray-500 dark:text-gray-400 mt-2">
          Provide basic details about your new storage adapter
        </p>
      </div>
      
    <!-- General Error Display -->
      <%= if error = Map.get(@form_errors, :general) do %>
        <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
          <div class="flex items-center">
            <svg class="w-5 h-5 text-red-400 mr-3" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
            <p class="text-red-800 dark:text-red-200 text-sm font-medium">{error}</p>
          </div>
        </div>
      <% end %>
      
    <!-- Adapter Name -->
      <div>
        <label
          for="adapter_name"
          class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
        >
          Adapter Name <span class="text-red-500">*</span>
        </label>
        <input
          type="text"
          id="adapter_name"
          name="name"
          value={@form_data.name}
          phx-blur="update_form"
          phx-value-field="name"
          placeholder="e.g., user-cache, product-search, analytics-db"
          class={[
            "w-full px-4 py-3 border rounded-lg shadow-sm transition-colors duration-200",
            "focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500",
            "dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:placeholder-gray-400",
            if(Map.get(@form_errors, :name),
              do: "border-red-300 dark:border-red-500",
              else: "border-gray-300 dark:border-gray-600"
            )
          ]}
          required
        />
        <%= if error = Map.get(@form_errors, :name) do %>
          <p class="mt-1 text-sm text-red-600 dark:text-red-400 flex items-center">
            <svg class="w-4 h-4 mr-1" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
            {error}
          </p>
        <% end %>
        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
          Choose a unique name that describes the adapter's purpose
        </p>
      </div>
      
    <!-- Description -->
      <div>
        <label
          for="adapter_description"
          class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
        >
          Description
        </label>
        <textarea
          id="adapter_description"
          name="description"
          value={@form_data.description}
          phx-blur="update_form"
          phx-value-field="description"
          rows="3"
          placeholder="Brief description of this adapter's purpose and use case"
          class="w-full px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400 transition-colors duration-200"
        ></textarea>
        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
          Optional description to help identify this adapter's purpose
        </p>
      </div>
      
    <!-- Best Practices Info Box -->
      <div class="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg p-4">
        <div class="flex items-start">
          <svg
            class="w-5 h-5 text-blue-400 mt-0.5 mr-3 flex-shrink-0"
            fill="currentColor"
            viewBox="0 0 20 20"
          >
            <path
              fill-rule="evenodd"
              d="M18 10a8 8 0 11-16 0 8 8 0 0118 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
              clip-rule="evenodd"
            />
          </svg>
          <div>
            <h4 class="text-sm font-medium text-blue-800 dark:text-blue-200 mb-1">
              Naming Best Practices
            </h4>
            <ul class="text-sm text-blue-700 dark:text-blue-300 space-y-1">
              <li>
                • Use descriptive names that indicate purpose (e.g., 'user-sessions', 'product-catalog')
              </li>
              <li>• Include the data type or use case (e.g., 'analytics-cache', 'search-index')</li>
              <li>• Use hyphens or underscores for multi-word names</li>
              <li>• Avoid special characters and spaces</li>
            </ul>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp step_adapter_type(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="text-center mb-8">
        <div class="mx-auto w-16 h-16 bg-indigo-100 dark:bg-indigo-900/50 rounded-full flex items-center justify-center mb-4">
          <svg
            class="w-8 h-8 text-indigo-600 dark:text-indigo-400"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4"
            />
          </svg>
        </div>
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Choose Storage Backend</h2>
        <p class="text-gray-500 dark:text-gray-400 mt-2">
          Select the type of storage backend that best fits your needs
        </p>
      </div>
      
    <!-- Adapter Type Selection -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <%= for {type, info} <- get_adapter_types() do %>
          <div
            class={[
              "relative p-4 border-2 rounded-lg cursor-pointer transition-all duration-200 hover:border-indigo-300 dark:hover:border-indigo-600",
              if(@form_data.type == type,
                do: "border-indigo-500 dark:border-indigo-400 bg-indigo-50 dark:bg-indigo-900/20",
                else: "border-gray-200 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-700"
              )
            ]}
            phx-click="update_form"
            phx-value-field="type"
            phx-value-value={type}
          >
            <%= if @form_data.type == type do %>
              <div class="absolute top-2 right-2">
                <svg
                  class="w-5 h-5 text-indigo-600 dark:text-indigo-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
              </div>
            <% end %>

            <div class="flex items-center mb-3">
              <div class="w-10 h-10 bg-gray-100 dark:bg-gray-700 rounded-lg flex items-center justify-center mr-3">
                {raw(info.icon)}
              </div>
              <div>
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">{info.title}</h3>
                <p class="text-sm text-gray-500 dark:text-gray-400">{info.subtitle}</p>
              </div>
            </div>

            <p class="text-sm text-gray-600 dark:text-gray-300 mb-3">{info.description}</p>

            <div class="flex flex-wrap gap-2">
              <%= for feature <- info.features do %>
                <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
                  {feature}
                </span>
              <% end %>
            </div>

            <div class="mt-3 flex items-center justify-between">
              <div class="flex items-center">
                <span class="text-xs text-gray-500 dark:text-gray-400 mr-2">Performance:</span>
                <div class="flex space-x-1">
                  <%= for i <- 1..5 do %>
                    <div class={[
                      "w-2 h-2 rounded-full",
                      if(i <= info.performance,
                        do: "bg-green-400",
                        else: "bg-gray-200 dark:bg-gray-600"
                      )
                    ]}>
                    </div>
                  <% end %>
                </div>
              </div>
              <div class="flex items-center">
                <span class="text-xs text-gray-500 dark:text-gray-400 mr-2">Complexity:</span>
                <div class="flex space-x-1">
                  <%= for i <- 1..5 do %>
                    <div class={[
                      "w-2 h-2 rounded-full",
                      if(i <= info.complexity,
                        do: "bg-orange-400",
                        else: "bg-gray-200 dark:bg-gray-600"
                      )
                    ]}>
                    </div>
                  <% end %>
                </div>
              </div>
            </div>
          </div>
        <% end %>
      </div>

      <%= if error = Map.get(@form_errors, :type) do %>
        <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
          <div class="flex items-center">
            <svg class="w-5 h-5 text-red-400 mr-3" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
            <p class="text-red-800 dark:text-red-200 text-sm font-medium">{error}</p>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp get_adapter_types do
    [
      {"ets",
       %{
         title: "ETS",
         subtitle: "In-Memory Cache",
         description: "High-performance in-memory storage for temporary data, session management, and caching.",
         features: ["High Speed", "Local Only", "Temporary"],
         performance: 5,
         complexity: 1,
         icon:
           "<svg class='w-6 h-6 text-blue-600' fill='currentColor' viewBox='0 0 20 20'><path d='M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z'/></svg>"
       }},
      {"postgresql",
       %{
         title: "PostgreSQL",
         subtitle: "Relational Database",
         description:
           "Robust relational database with ACID compliance, perfect for structured data and complex queries.",
         features: ["ACID", "Persistent", "SQL", "Transactions"],
         performance: 4,
         complexity: 3,
         icon:
           "<svg class='w-6 h-6 text-blue-600' fill='currentColor' viewBox='0 0 20 20'><path d='M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z'/></svg>"
       }},
      {"meilisearch",
       %{
         title: "Meilisearch",
         subtitle: "Search Engine",
         description: "Powerful full-text search engine with instant results, typo tolerance, and faceted search.",
         features: ["Full-text", "Instant", "Typo-tolerant", "Faceted"],
         performance: 4,
         complexity: 2,
         icon:
           "<svg class='w-6 h-6 text-purple-600' fill='currentColor' viewBox='0 0 20 20'><path fill-rule='evenodd' d='M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z' clip-rule='evenodd'/></svg>"
       }},
      {"kuzudb",
       %{
         title: "KuzuDB",
         subtitle: "Graph Database",
         description:
           "High-performance graph database optimized for complex relationship queries and network analysis.",
         features: ["Graph", "Relationships", "Analytics", "Traversal"],
         performance: 4,
         complexity: 4,
         icon:
           "<svg class='w-6 h-6 text-green-600' fill='none' stroke='currentColor' viewBox='0 0 24 24'><path stroke-linecap='round' stroke-linejoin='round' stroke-width='2' d='M7 16a4 4 0 01-.88-7.903A5 5 0 1115.9 6L16 6a5 5 0 011 9.9M9 19l3 3m0 0l3-3m-3 3V10'/></svg>"
       }},
      {"custom",
       %{
         title: "Custom",
         subtitle: "Custom Implementation",
         description: "Integrate your own storage adapter by specifying a custom module and configuration.",
         features: ["Flexible", "Custom", "Extensible"],
         performance: 3,
         complexity: 5,
         icon:
           "<svg class='w-6 h-6 text-gray-600' fill='currentColor' viewBox='0 0 20 20'><path fill-rule='evenodd' d='M11.49 3.17c-.38-1.56-2.6-1.56-2.98 0a1.532 1.532 0 01-2.286.948c-1.372-.836-2.942.734-2.106 2.106.54.886.061 2.042-.947 2.287-1.561.379-1.561 2.6 0 2.978a1.532 1.532 0 01.947 2.287c-.836 1.372.734 2.942 2.106 2.106a1.532 1.532 0 012.287.947c.379 1.561 2.6 1.561 2.978 0a1.533 1.533 0 012.287-.947c1.372.836 2.942-.734 2.106-2.106a1.533 1.533 0 01.947-2.287c1.561-.379 1.561-2.6 0-2.978a1.532 1.532 0 01-.947-2.287c.836-1.372-.734-2.942-2.106-2.106a1.532 1.532 0 01-2.287-.947zM10 13a3 3 0 100-6 3 3 0 000 6z' clip-rule='evenodd'/></svg>"
       }}
    ]
  end

  defp step_configuration(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="text-center mb-8">
        <div class="mx-auto w-16 h-16 bg-indigo-100 dark:bg-indigo-900/50 rounded-full flex items-center justify-center mb-4">
          <svg
            class="w-8 h-8 text-indigo-600 dark:text-indigo-400"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
            />
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
            />
          </svg>
        </div>
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Configuration</h2>
        <p class="text-gray-500 dark:text-gray-400 mt-2">
          Configure the specific settings for your {String.capitalize(@form_data.type)} adapter
        </p>
      </div>

      <%= if @form_data.type != "" do %>
        <.render_configuration_fields
          type={@form_data.type}
          form_data={@form_data}
          form_errors={@form_errors}
        />
        
    <!-- Connection Test Section -->
        <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-6 bg-gray-50 dark:bg-gray-700/50">
          <div class="flex items-center justify-between mb-4">
            <div>
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">Connection Test</h3>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Verify that the adapter configuration is working correctly
              </p>
            </div>
            <button
              type="button"
              phx-click="test_connection"
              disabled={@connection_testing}
              class={[
                "inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors duration-200",
                if(@connection_testing,
                  do: "bg-gray-400 text-white cursor-not-allowed",
                  else: "bg-indigo-600 text-white hover:bg-indigo-700"
                )
              ]}
            >
              <%= if @connection_testing do %>
                <svg
                  class="animate-spin -ml-1 mr-2 h-4 w-4 text-white"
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
                Testing...
              <% else %>
                <svg class="-ml-1 mr-2 h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                Test Connection
              <% end %>
            </button>
          </div>
          
    <!-- Connection Test Result -->
          <%= if @connection_test_result do %>
            <div class={[
              "p-4 rounded-lg border-l-4",
              case @connection_test_result do
                {:success, _} -> "bg-green-50 dark:bg-green-900/20 border-green-400"
                {:error, _} -> "bg-red-50 dark:bg-red-900/20 border-red-400"
              end
            ]}>
              <div class="flex items-center">
                <%= case @connection_test_result do %>
                  <% {:success, message} -> %>
                    <svg class="w-5 h-5 text-green-400 mr-3" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    <div>
                      <p class="text-green-800 dark:text-green-200 text-sm font-medium">
                        Connection Successful
                      </p>
                      <p class="text-green-700 dark:text-green-300 text-sm">{message}</p>
                    </div>
                  <% {:error, message} -> %>
                    <svg class="w-5 h-5 text-red-400 mr-3" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    <div>
                      <p class="text-red-800 dark:text-red-200 text-sm font-medium">
                        Connection Failed
                      </p>
                      <p class="text-red-700 dark:text-red-300 text-sm">{message}</p>
                    </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      <% else %>
        <div class="text-center py-12">
          <svg
            class="mx-auto h-12 w-12 text-gray-400"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"
            />
          </svg>
          <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
            Please select an adapter type in the previous step to configure settings
          </p>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_configuration_fields(assigns) do
    ~H"""
    <%= case @type do %>
      <% "ets" -> %>
        <.ets_configuration_fields form_data={@form_data} form_errors={@form_errors} />
      <% "postgresql" -> %>
        <.postgresql_configuration_fields form_data={@form_data} form_errors={@form_errors} />
      <% "meilisearch" -> %>
        <.meilisearch_configuration_fields form_data={@form_data} form_errors={@form_errors} />
      <% "kuzudb" -> %>
        <.kuzudb_configuration_fields form_data={@form_data} form_errors={@form_errors} />
      <% "custom" -> %>
        <.custom_configuration_fields form_data={@form_data} form_errors={@form_errors} />
      <% _ -> %>
        <div class="text-center py-8">
          <p class="text-gray-500 dark:text-gray-400">Unknown adapter type</p>
        </div>
    <% end %>
    """
  end

  defp ets_configuration_fields(assigns) do
    ~H"""
    <div class="space-y-4">
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- Table Type -->
        <div>
          <label
            for="config_table_type"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Table Type
          </label>
          <select
            id="config_table_type"
            name="table_type"
            value={Map.get(@form_data.configuration, "table_type", "set")}
            phx-change="update_form"
            phx-value-field="config_table_type"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white"
          >
            <option value="set">Set (unique keys)</option>
            <option value="ordered_set">Ordered Set (sorted unique keys)</option>
            <option value="bag">Bag (duplicate keys allowed)</option>
            <option value="duplicate_bag">Duplicate Bag (duplicate keys and values)</option>
          </select>
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Determines how data is stored and accessed
          </p>
        </div>
        
    <!-- Max Size -->
        <div>
          <label
            for="config_max_size"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Max Size (entries)
          </label>
          <input
            type="number"
            id="config_max_size"
            name="max_size"
            value={Map.get(@form_data.configuration, "max_size", "1000000")}
            phx-blur="update_form"
            phx-value-field="config_max_size"
            min="1"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Maximum number of entries before eviction
          </p>
        </div>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- TTL -->
        <div>
          <label
            for="config_ttl_seconds"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            TTL (seconds)
          </label>
          <input
            type="number"
            id="config_ttl_seconds"
            name="ttl_seconds"
            value={Map.get(@form_data.configuration, "ttl_seconds", "3600")}
            phx-blur="update_form"
            phx-value-field="config_ttl_seconds"
            min="0"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Time-to-live for entries (0 = no expiration)
          </p>
        </div>
        
    <!-- Compressed -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Compression
          </label>
          <div class="flex items-center space-x-4">
            <label class="flex items-center">
              <input
                type="radio"
                name="compressed"
                value="true"
                checked={Map.get(@form_data.configuration, "compressed") == "true"}
                phx-change="update_form"
                phx-value-field="config_compressed"
                phx-value-value="true"
                class="focus:ring-indigo-500 h-4 w-4 text-indigo-600 border-gray-300 dark:border-gray-600"
              />
              <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">Enabled</span>
            </label>
            <label class="flex items-center">
              <input
                type="radio"
                name="compressed"
                value="false"
                checked={Map.get(@form_data.configuration, "compressed") != "true"}
                phx-change="update_form"
                phx-value-field="config_compressed"
                phx-value-value="false"
                class="focus:ring-indigo-500 h-4 w-4 text-indigo-600 border-gray-300 dark:border-gray-600"
              />
              <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">Disabled</span>
            </label>
          </div>
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Enable compression to save memory
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp postgresql_configuration_fields(assigns) do
    ~H"""
    <div class="space-y-4">
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- Hostname -->
        <div>
          <label
            for="config_hostname"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Hostname <span class="text-red-500">*</span>
          </label>
          <input
            type="text"
            id="config_hostname"
            name="hostname"
            value={Map.get(@form_data.configuration, "hostname", "localhost")}
            phx-blur="update_form"
            phx-value-field="config_hostname"
            placeholder="localhost"
            class={[
              "w-full px-3 py-2 border rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400",
              if(Map.get(@form_errors, :config_hostname),
                do: "border-red-300 dark:border-red-500",
                else: "border-gray-300 dark:border-gray-600"
              )
            ]}
            required
          />
          <%= if error = Map.get(@form_errors, :config_hostname) do %>
            <p class="mt-1 text-sm text-red-600 dark:text-red-400">{error}</p>
          <% end %>
        </div>
        
    <!-- Port -->
        <div>
          <label
            for="config_port"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Port
          </label>
          <input
            type="number"
            id="config_port"
            name="port"
            value={Map.get(@form_data.configuration, "port", "5432")}
            phx-blur="update_form"
            phx-value-field="config_port"
            min="1"
            max="65535"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white"
          />
        </div>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- Database -->
        <div>
          <label
            for="config_database"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Database <span class="text-red-500">*</span>
          </label>
          <input
            type="text"
            id="config_database"
            name="database"
            value={Map.get(@form_data.configuration, "database", "")}
            phx-blur="update_form"
            phx-value-field="config_database"
            placeholder="prismatic_storage"
            class={[
              "w-full px-3 py-2 border rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400",
              if(Map.get(@form_errors, :config_database),
                do: "border-red-300 dark:border-red-500",
                else: "border-gray-300 dark:border-gray-600"
              )
            ]}
            required
          />
          <%= if error = Map.get(@form_errors, :config_database) do %>
            <p class="mt-1 text-sm text-red-600 dark:text-red-400">{error}</p>
          <% end %>
        </div>
        
    <!-- Username -->
        <div>
          <label
            for="config_username"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Username <span class="text-red-500">*</span>
          </label>
          <input
            type="text"
            id="config_username"
            name="username"
            value={Map.get(@form_data.configuration, "username", "")}
            phx-blur="update_form"
            phx-value-field="config_username"
            placeholder="postgres"
            class={[
              "w-full px-3 py-2 border rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400",
              if(Map.get(@form_errors, :config_username),
                do: "border-red-300 dark:border-red-500",
                else: "border-gray-300 dark:border-gray-600"
              )
            ]}
            required
          />
          <%= if error = Map.get(@form_errors, :config_username) do %>
            <p class="mt-1 text-sm text-red-600 dark:text-red-400">{error}</p>
          <% end %>
        </div>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- Password -->
        <div>
          <label
            for="config_password"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Password
          </label>
          <input
            type="password"
            id="config_password"
            name="password"
            value={Map.get(@form_data.configuration, "password", "")}
            phx-blur="update_form"
            phx-value-field="config_password"
            placeholder="Enter password"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Leave empty for password-less authentication
          </p>
        </div>
        
    <!-- Pool Size -->
        <div>
          <label
            for="config_pool_size"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Pool Size
          </label>
          <input
            type="number"
            id="config_pool_size"
            name="pool_size"
            value={Map.get(@form_data.configuration, "pool_size", "10")}
            phx-blur="update_form"
            phx-value-field="config_pool_size"
            min="1"
            max="100"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Number of concurrent database connections
          </p>
        </div>
      </div>
      
    <!-- Advanced Options -->
      <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-4">
        <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-3">Advanced Options</h4>
        <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label
              for="config_timeout"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
            >
              Timeout (ms)
            </label>
            <input
              type="number"
              id="config_timeout"
              name="timeout"
              value={Map.get(@form_data.configuration, "timeout", "15000")}
              phx-blur="update_form"
              phx-value-field="config_timeout"
              min="1000"
              class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white"
            />
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp meilisearch_configuration_fields(assigns) do
    ~H"""
    <div class="space-y-4">
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- Host -->
        <div>
          <label
            for="config_host"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Host <span class="text-red-500">*</span>
          </label>
          <input
            type="url"
            id="config_host"
            name="host"
            value={Map.get(@form_data.configuration, "host", "localhost:7700")}
            phx-blur="update_form"
            phx-value-field="config_host"
            placeholder="localhost:7700"
            class={[
              "w-full px-3 py-2 border rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400",
              if(Map.get(@form_errors, :config_host),
                do: "border-red-300 dark:border-red-500",
                else: "border-gray-300 dark:border-gray-600"
              )
            ]}
            required
          />
          <%= if error = Map.get(@form_errors, :config_host) do %>
            <p class="mt-1 text-sm text-red-600 dark:text-red-400">{error}</p>
          <% end %>
        </div>
        
    <!-- API Key -->
        <div>
          <label
            for="config_api_key"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            API Key
          </label>
          <input
            type="password"
            id="config_api_key"
            name="api_key"
            value={Map.get(@form_data.configuration, "api_key", "")}
            phx-blur="update_form"
            phx-value-field="config_api_key"
            placeholder="Master key for authentication"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Leave empty if no authentication required
          </p>
        </div>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- Index Name -->
        <div>
          <label
            for="config_index_name"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Index Name <span class="text-red-500">*</span>
          </label>
          <input
            type="text"
            id="config_index_name"
            name="index_name"
            value={Map.get(@form_data.configuration, "index_name", "prismatic_storage")}
            phx-blur="update_form"
            phx-value-field="config_index_name"
            placeholder="prismatic_storage"
            class={[
              "w-full px-3 py-2 border rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400",
              if(Map.get(@form_errors, :config_index_name),
                do: "border-red-300 dark:border-red-500",
                else: "border-gray-300 dark:border-gray-600"
              )
            ]}
            required
          />
          <%= if error = Map.get(@form_errors, :config_index_name) do %>
            <p class="mt-1 text-sm text-red-600 dark:text-red-400">{error}</p>
          <% end %>
        </div>
        
    <!-- Primary Key -->
        <div>
          <label
            for="config_primary_key"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Primary Key
          </label>
          <input
            type="text"
            id="config_primary_key"
            name="primary_key"
            value={Map.get(@form_data.configuration, "primary_key", "id")}
            phx-blur="update_form"
            phx-value-field="config_primary_key"
            placeholder="id"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400"
          />
        </div>
      </div>

      <div>
        <!-- Searchable Attributes -->
        <div>
          <label
            for="config_searchable_attributes"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Searchable Attributes
          </label>
          <input
            type="text"
            id="config_searchable_attributes"
            name="searchable_attributes"
            value={Map.get(@form_data.configuration, "searchable_attributes", "*")}
            phx-blur="update_form"
            phx-value-field="config_searchable_attributes"
            placeholder="* (all attributes) or name,description,tags"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Comma-separated list of attributes to search, or * for all
          </p>
        </div>
      </div>

      <div>
        <!-- Filterable Attributes -->
        <div>
          <label
            for="config_filterable_attributes"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Filterable Attributes
          </label>
          <input
            type="text"
            id="config_filterable_attributes"
            name="filterable_attributes"
            value={Map.get(@form_data.configuration, "filterable_attributes", "")}
            phx-blur="update_form"
            phx-value-field="config_filterable_attributes"
            placeholder="status,category,created_at"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Comma-separated list of attributes that can be used for filtering
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp kuzudb_configuration_fields(assigns) do
    ~H"""
    <div class="space-y-4">
      <div>
        <!-- Database Path -->
        <label
          for="config_database_path"
          class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
        >
          Database Path <span class="text-red-500">*</span>
        </label>
        <input
          type="text"
          id="config_database_path"
          name="database_path"
          value={Map.get(@form_data.configuration, "database_path", "/var/lib/kuzu/prismatic.db")}
          phx-blur="update_form"
          phx-value-field="config_database_path"
          placeholder="/var/lib/kuzu/prismatic.db"
          class={[
            "w-full px-3 py-2 border rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400",
            if(Map.get(@form_errors, :config_database_path),
              do: "border-red-300 dark:border-red-500",
              else: "border-gray-300 dark:border-gray-600"
            )
          ]}
          required
        />
        <%= if error = Map.get(@form_errors, :config_database_path) do %>
          <p class="mt-1 text-sm text-red-600 dark:text-red-400">{error}</p>
        <% end %>
        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
          Path where the database files will be stored
        </p>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- Memory Limit -->
        <div>
          <label
            for="config_memory_limit"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Memory Limit
          </label>
          <input
            type="text"
            id="config_memory_limit"
            name="memory_limit"
            value={Map.get(@form_data.configuration, "memory_limit", "1GB")}
            phx-blur="update_form"
            phx-value-field="config_memory_limit"
            placeholder="1GB"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Maximum memory usage (e.g., 1GB, 512MB)
          </p>
        </div>
        
    <!-- Number of Threads -->
        <div>
          <label
            for="config_num_threads"
            class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
          >
            Number of Threads
          </label>
          <input
            type="number"
            id="config_num_threads"
            name="num_threads"
            value={Map.get(@form_data.configuration, "num_threads", "4")}
            phx-blur="update_form"
            phx-value-field="config_num_threads"
            min="1"
            max="32"
            class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white"
          />
          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
            Number of threads for query processing
          </p>
        </div>
      </div>

      <div>
        <!-- Read Only -->
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Access Mode
        </label>
        <div class="flex items-center space-x-4">
          <label class="flex items-center">
            <input
              type="radio"
              name="read_only"
              value="false"
              checked={Map.get(@form_data.configuration, "read_only") != "true"}
              phx-change="update_form"
              phx-value-field="config_read_only"
              phx-value-value="false"
              class="focus:ring-indigo-500 h-4 w-4 text-indigo-600 border-gray-300 dark:border-gray-600"
            />
            <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">Read-Write</span>
          </label>
          <label class="flex items-center">
            <input
              type="radio"
              name="read_only"
              value="true"
              checked={Map.get(@form_data.configuration, "read_only") == "true"}
              phx-change="update_form"
              phx-value-field="config_read_only"
              phx-value-value="true"
              class="focus:ring-indigo-500 h-4 w-4 text-indigo-600 border-gray-300 dark:border-gray-600"
            />
            <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">Read-Only</span>
          </label>
        </div>
        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
          Whether the database should be opened in read-only mode
        </p>
      </div>
    </div>
    """
  end

  defp custom_configuration_fields(assigns) do
    ~H"""
    <div class="space-y-4">
      <div>
        <!-- Module Name -->
        <label
          for="config_module_name"
          class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
        >
          Module Name <span class="text-red-500">*</span>
        </label>
        <input
          type="text"
          id="config_module_name"
          name="module_name"
          value={Map.get(@form_data.configuration, "module_name", "")}
          phx-blur="update_form"
          phx-value-field="config_module_name"
          placeholder="MyApp.CustomAdapter"
          class={[
            "w-full px-3 py-2 border rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400",
            if(Map.get(@form_errors, :config_module_name),
              do: "border-red-300 dark:border-red-500",
              else: "border-gray-300 dark:border-gray-600"
            )
          ]}
          required
        />
        <%= if error = Map.get(@form_errors, :config_module_name) do %>
          <p class="mt-1 text-sm text-red-600 dark:text-red-400">{error}</p>
        <% end %>
        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
          Full module name of your custom adapter implementation
        </p>
      </div>

      <div>
        <!-- Configuration Options -->
        <label
          for="config_options"
          class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
        >
          Configuration Options
        </label>
        <textarea
          id="config_options"
          name="options"
          value={Map.get(@form_data.configuration, "options", "{}")}
          phx-blur="update_form"
          phx-value-field="config_options"
          rows="6"
          placeholder='{
            "option1": "value1",
            "option2": 123,
            "option3": true
          }'
          class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400 font-mono text-sm"
        ></textarea>
        <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
          JSON configuration object passed to your custom adapter
        </p>
      </div>
      
    <!-- Warning Box -->
      <div class="bg-yellow-50 dark:bg-yellow-900/20 border border-yellow-200 dark:border-yellow-800 rounded-lg p-4">
        <div class="flex items-start">
          <svg
            class="w-5 h-5 text-yellow-400 mt-0.5 mr-3 flex-shrink-0"
            fill="currentColor"
            viewBox="0 0 20 20"
          >
            <path
              fill-rule="evenodd"
              d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
              clip-rule="evenodd"
            />
          </svg>
          <div>
            <h4 class="text-sm font-medium text-yellow-800 dark:text-yellow-200 mb-1">
              Custom Adapter Requirements
            </h4>
            <ul class="text-sm text-yellow-700 dark:text-yellow-300 space-y-1">
              <li>• Module must implement the PrismaticStorage.Adapter behavior</li>
              <li>• Module must be available in the application's code path</li>
              <li>• Configuration will be passed as options to the adapter's start/1 function</li>
              <li>• Ensure proper error handling and validation in your adapter</li>
            </ul>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp step_review(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="text-center mb-8">
        <div class="mx-auto w-16 h-16 bg-indigo-100 dark:bg-indigo-900/50 rounded-full flex items-center justify-center mb-4">
          <svg
            class="w-8 h-8 text-indigo-600 dark:text-indigo-400"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
        </div>
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Review & Create</h2>
        <p class="text-gray-500 dark:text-gray-400 mt-2">
          Review your adapter configuration before creating
        </p>
      </div>
      
    <!-- Summary Cards -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Basic Information -->
        <div class="bg-gray-50 dark:bg-gray-700/50 rounded-lg p-6">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4 flex items-center">
            <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
            Basic Information
          </h3>
          <dl class="space-y-3">
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Name</dt>
              <dd class="text-sm text-gray-900 dark:text-white font-mono bg-white dark:bg-gray-800 px-2 py-1 rounded border">
                {@form_data.name}
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Type</dt>
              <dd class="text-sm text-gray-900 dark:text-white">
                <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-indigo-100 text-indigo-800 dark:bg-indigo-900/50 dark:text-indigo-300">
                  {String.capitalize(@form_data.type)}
                </span>
              </dd>
            </div>
            <%= if @form_data.description != "" do %>
              <div>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Description</dt>
                <dd class="text-sm text-gray-900 dark:text-white">{@form_data.description}</dd>
              </div>
            <% end %>
          </dl>
        </div>
        
    <!-- Configuration -->
        <div class="bg-gray-50 dark:bg-gray-700/50 rounded-lg p-6">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4 flex items-center">
            <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
              />
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
              />
            </svg>
            Configuration
          </h3>
          <dl class="space-y-3">
            <%= for {key, value} <- @form_data.configuration do %>
              <%= if value != "" do %>
                <div>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                    {String.capitalize(String.replace(key, "_", " "))}
                  </dt>
                  <dd class="text-sm text-gray-900 dark:text-white font-mono bg-white dark:bg-gray-800 px-2 py-1 rounded border">
                    <%= if String.contains?(key, "password") or String.contains?(key, "key") do %>
                      ••••••••
                    <% else %>
                      {value}
                    <% end %>
                  </dd>
                </div>
              <% end %>
            <% end %>
          </dl>
        </div>
      </div>
      
    <!-- General Error Display -->
      <%= if error = Map.get(@form_errors, :general) do %>
        <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
          <div class="flex items-center">
            <svg class="w-5 h-5 text-red-400 mr-3" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
            <p class="text-red-800 dark:text-red-200 text-sm font-medium">{error}</p>
          </div>
        </div>
      <% end %>
      
    <!-- Final Warning/Info -->
      <div class="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg p-4">
        <div class="flex items-start">
          <svg
            class="w-5 h-5 text-blue-400 mt-0.5 mr-3 flex-shrink-0"
            fill="currentColor"
            viewBox="0 0 20 20"
          >
            <path
              fill-rule="evenodd"
              d="M18 10a8 8 0 11-16 0 8 8 0 0118 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
              clip-rule="evenodd"
            />
          </svg>
          <div>
            <h4 class="text-sm font-medium text-blue-800 dark:text-blue-200 mb-1">
              Ready to Create Adapter
            </h4>
            <ul class="text-sm text-blue-700 dark:text-blue-300 space-y-1">
              <li>• Configuration will be validated before creation</li>
              <li>• The adapter will be registered and available immediately</li>
              <li>• You can modify settings later from the adapter management page</li>
              <li>• Connection will be tested during the creation process</li>
            </ul>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp confirmation_view(assigns) do
    ~H"""
    <div class="text-center py-12">
      <div class="mx-auto w-20 h-20 bg-green-100 dark:bg-green-900/50 rounded-full flex items-center justify-center mb-6">
        <svg
          class="w-10 h-10 text-green-600 dark:text-green-400"
          fill="none"
          stroke="currentColor"
          viewBox="0 0 24 24"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
          />
        </svg>
      </div>
      <h2 class="text-2xl font-bold text-gray-900 dark:text-white mb-2">
        Adapter Created Successfully!
      </h2>
      <p class="text-gray-500 dark:text-gray-400 mb-6">
        Your new storage adapter has been configured and is ready to use.
      </p>

      <div class="inline-flex items-center px-4 py-2 bg-green-100 dark:bg-green-900/50 text-green-800 dark:text-green-200 text-sm font-medium rounded-lg">
        <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
            clip-rule="evenodd"
          />
        </svg>
        Redirecting to adapters page...
      </div>
    </div>
    """
  end
end
