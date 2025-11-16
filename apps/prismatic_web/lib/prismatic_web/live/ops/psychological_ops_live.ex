defmodule PrismaticWeb.Ops.PsychologicalOpsLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Ops.PsychologicalOps.AuthorizationFramework
  alias PrismaticWeb.Ops.PsychologicalOps.ExecutionMonitor
  alias PrismaticWeb.Ops.PsychologicalOps.OperationsRegistry
  alias PrismaticWeb.Security.PsychologicalOpsValidator

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    operations = OperationsRegistry.all_operations()

    # Mock user clearance for demo
    user_clearance = %{
      level: :L4,
      user_id: "analyst_001",
      approved_operations: [:all],
      restrictions: []
    }

    socket =
      socket
      |> assign(:operations, operations)
      |> assign(:selected_operation, nil)
      |> assign(:operation_result, nil)
      |> assign(:user_clearance, user_clearance)
      |> assign(:active_operations, [])
      |> assign(:filter_category, :all)
      |> assign(:filter_auth_level, :all)
      |> assign(:filter_risk_level, :all)
      |> assign(:page_title, "Psychological Operations")

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_operation", %{"operation_id" => operation_id_str}, socket) do
    case PsychologicalOpsValidator.validate_operation_id(operation_id_str) do
      {:ok, operation_id} ->
        case OperationsRegistry.get_operation(operation_id) do
          operation when not is_nil(operation) ->
            {:noreply, assign(socket, :selected_operation, operation)}

          nil ->
            {:noreply, put_flash(socket, :error, "Operation not found")}
        end

      {:error, :invalid_operation_id} ->
        Logger.warning("SECURITY: Invalid operation selection attempted", operation_id: operation_id_str)
        {:noreply, put_flash(socket, :error, "Invalid operation")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_operation", %{"operation_id" => operation_id_str}, socket) do
    case PsychologicalOpsValidator.validate_operation_id(operation_id_str) do
      {:ok, operation_id} ->
        user_clearance = socket.assigns.user_clearance

        if AuthorizationFramework.authorized?(user_clearance, operation_id) do
          execute_psychological_operation(operation_id, socket)
        else
          {:noreply, put_flash(socket, :error, "Insufficient authorization for this operation")}
        end

      {:error, :invalid_operation_id} ->
        Logger.warning("SECURITY: Invalid operation execution attempted", operation_id: operation_id_str)
        {:noreply, put_flash(socket, :error, "Invalid operation")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_category", %{"category" => category}, socket) do
    category_atom =
      if category == "all" do
        :all
      else
        case PsychologicalOpsValidator.validate_category(category) do
          {:ok, atom} -> atom
          {:error, :invalid_category} -> :all
        end
      end

    {:noreply, assign(socket, :filter_category, category_atom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_auth_level", %{"level" => level}, socket) do
    level_atom =
      if level == "all" do
        :all
      else
        case PsychologicalOpsValidator.validate_auth_level(level) do
          {:ok, atom} -> atom
          {:error, :invalid_auth_level} -> :all
        end
      end

    {:noreply, assign(socket, :filter_auth_level, level_atom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_risk_level", %{"risk" => risk}, socket) do
    risk_atom =
      if risk == "all" do
        :all
      else
        case PsychologicalOpsValidator.validate_risk_level(risk) do
          {:ok, atom} -> atom
          {:error, :invalid_risk_level} -> :all
        end
      end

    {:noreply, assign(socket, :filter_risk_level, risk_atom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_filters", _params, socket) do
    socket =
      socket
      |> assign(:filter_category, :all)
      |> assign(:filter_auth_level, :all)
      |> assign(:filter_risk_level, :all)

    {:noreply, socket}
  end

  # Private functions

  defp execute_psychological_operation(operation_id, socket) do
    user_clearance = socket.assigns.user_clearance
    operation = OperationsRegistry.get_operation(operation_id)

    # Mock parameters for demo
    mock_params = build_mock_parameters(operation_id)

    AuthorizationFramework.log_operation_attempt(user_clearance, operation_id, mock_params)

    # Start monitoring
    {:ok, operation_ref} =
      ExecutionMonitor.start_operation(operation_id, user_clearance.user_id, mock_params)

    # Execute operation
    result = execute_operation_function(operation, mock_params)

    # Complete monitoring
    ExecutionMonitor.complete_operation(operation_ref, result)
    AuthorizationFramework.log_operation_success(user_clearance, operation_id, result)

    socket =
      socket
      |> assign(:operation_result, result)
      |> put_flash(:info, "Operation executed successfully")

    {:noreply, socket}
  end

  defp execute_operation_function(operation, params) do
    apply(operation.module, operation.function, [params])
  end

  defp build_mock_parameters(operation_id) do
    case operation_id do
      :nudge_architecture_analysis ->
        %{
          target_domain: "E-commerce checkout flow",
          decision_points: ["Payment method", "Shipping speed", "Additional services"],
          choice_architecture: %{options: ["standard", "premium"], defaults: "premium", context: "checkout"}
        }

      :crowd_psychology_analysis ->
        %{
          crowd_data: %{size: 5000, composition: "diverse", context: "social_media"},
          behavioral_patterns: ["Rapid opinion shift", "Emotional contagion"],
          influence_vectors: ["Key influencers", "Coordinated messaging"]
        }

      :confirmation_bias_exploitation ->
        %{
          information_source: "Social media algorithm",
          content_samples: Enum.map(1..100, fn i -> "Content sample #{i}" end),
          user_beliefs: %{core_beliefs: ["belief_a", "belief_b"], preferences: ["pref_1"]}
        }

      :pretexting_pattern_recognition ->
        %{
          interaction_logs: Enum.map(1..50, fn i -> "Interaction #{i}" end),
          identity_claims: ["IT Support", "Corporate Representative"],
          pretext_scenarios: ["Emergency access request", "System maintenance"]
        }

      _ ->
        %{}
    end
  end

  defp filtered_operations(operations, category, auth_level, risk_level) do
    operations
    |> filter_by_category(category)
    |> filter_by_auth_level(auth_level)
    |> filter_by_risk_level(risk_level)
  end

  defp filter_by_category(operations, :all), do: operations

  defp filter_by_category(operations, category) do
    Enum.filter(operations, &(&1.category == category))
  end

  defp filter_by_auth_level(operations, :all), do: operations

  defp filter_by_auth_level(operations, level) do
    Enum.filter(operations, &(&1.authorization_level == level))
  end

  defp filter_by_risk_level(operations, :all), do: operations

  defp filter_by_risk_level(operations, risk) do
    Enum.filter(operations, &(&1.risk_level == risk))
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    filtered_ops =
      filtered_operations(
        assigns.operations,
        assigns.filter_category,
        assigns.filter_auth_level,
        assigns.filter_risk_level
      )

    assigns = assign(assigns, :filtered_operations, filtered_ops)

    ~H"""
    <div class="container mx-auto px-4 py-8">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
          Psychological Operations
        </h1>
        <p class="text-lg text-gray-600 dark:text-gray-400">
          Advanced psychological influence detection and analysis operations. 28 operations across 4 domains.
        </p>
        <div class="mt-4 flex items-center gap-4">
          <span class="px-3 py-1 bg-blue-100 text-blue-800 rounded-full text-sm font-medium">
            Clearance: {@user_clearance.level}
          </span>
          <span class="px-3 py-1 bg-green-100 text-green-800 rounded-full text-sm font-medium">
            User: {@user_clearance.user_id}
          </span>
          <span class="px-3 py-1 bg-purple-100 text-purple-800 rounded-full text-sm font-medium">
            Defensive Only
          </span>
        </div>
      </div>
      
    <!-- Filters -->
      <div class="mb-6 p-4 bg-gray-50 dark:bg-gray-800 rounded-lg">
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Category
            </label>
            <select
              phx-change="filter_category"
              name="category"
              class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600"
            >
              <option value="all" selected={@filter_category == :all}>All Categories</option>
              <option
                value="behavioral_influence"
                selected={@filter_category == :behavioral_influence}
              >
                Behavioral Influence
              </option>
              <option value="mass_psychology" selected={@filter_category == :mass_psychology}>
                Mass Psychology
              </option>
              <option value="cognitive_bias" selected={@filter_category == :cognitive_bias}>
                Cognitive Bias
              </option>
              <option value="social_engineering" selected={@filter_category == :social_engineering}>
                Social Engineering
              </option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Authorization Level
            </label>
            <select
              phx-change="filter_auth_level"
              name="level"
              class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600"
            >
              <option value="all" selected={@filter_auth_level == :all}>All Levels</option>
              <option value="L2" selected={@filter_auth_level == :L2}>L2 - Basic</option>
              <option value="L3" selected={@filter_auth_level == :L3}>L3 - Advanced</option>
              <option value="L4" selected={@filter_auth_level == :L4}>L4 - Critical</option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Risk Level
            </label>
            <select
              phx-change="filter_risk_level"
              name="risk"
              class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600"
            >
              <option value="all" selected={@filter_risk_level == :all}>All Risks</option>
              <option value="medium" selected={@filter_risk_level == :medium}>Medium</option>
              <option value="high" selected={@filter_risk_level == :high}>High</option>
              <option value="critical" selected={@filter_risk_level == :critical}>Critical</option>
            </select>
          </div>

          <div class="flex items-end">
            <button
              phx-click="clear_filters"
              class="w-full px-4 py-2 bg-gray-600 text-white rounded-md hover:bg-gray-700"
            >
              Clear Filters
            </button>
          </div>
        </div>

        <div class="mt-4 text-sm text-gray-600 dark:text-gray-400">
          Showing {length(@filtered_operations)} of {length(@operations)} operations
        </div>
      </div>
      
    <!-- Operations Grid -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
        <%= for operation <- @filtered_operations do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex justify-between items-start mb-4">
              <h3 class="text-xl font-semibold text-gray-900 dark:text-white">
                {operation.name}
              </h3>
              <span class={"px-2 py-1 rounded text-xs font-medium #{auth_level_class(operation.authorization_level)}"}>
                {operation.authorization_level}
              </span>
            </div>

            <p class="text-gray-600 dark:text-gray-400 mb-4">
              {operation.description}
            </p>

            <div class="flex flex-wrap gap-2 mb-4">
              <span class={"px-2 py-1 rounded-full text-xs font-medium #{category_class(operation.category)}"}>
                {format_category(operation.category)}
              </span>
              <span class={"px-2 py-1 rounded-full text-xs font-medium #{risk_class(operation.risk_level)}"}>
                Risk: {operation.risk_level}
              </span>
              <span class="px-2 py-1 bg-gray-100 text-gray-800 rounded-full text-xs font-medium">
                {operation.estimated_duration} min
              </span>
            </div>

            <div class="flex gap-2">
              <button
                phx-click="select_operation"
                phx-value-operation_id={operation.id}
                class="flex-1 px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700"
              >
                View Details
              </button>
              <button
                phx-click="execute_operation"
                phx-value-operation_id={operation.id}
                class="flex-1 px-4 py-2 bg-green-600 text-white rounded-md hover:bg-green-700"
                disabled={!AuthorizationFramework.authorized?(@user_clearance, operation.id)}
              >
                Execute
              </button>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Operation Result -->
      <%= if @operation_result do %>
        <div class="mb-8 p-6 bg-white dark:bg-gray-800 rounded-lg shadow-md border border-gray-200 dark:border-gray-700">
          <h2 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">
            Operation Result
          </h2>
          <pre class="bg-gray-50 dark:bg-gray-900 p-4 rounded-md overflow-x-auto text-sm"><%= Jason.encode!(@operation_result, pretty: true) %></pre>
        </div>
      <% end %>
      
    <!-- Statistics -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md p-6">
          <div class="text-3xl font-bold text-blue-600">{length(@operations)}</div>
          <div class="text-gray-600 dark:text-gray-400">Total Operations</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md p-6">
          <div class="text-3xl font-bold text-green-600">
            {Enum.count(@operations, &(&1.authorization_level == :L2))}
          </div>
          <div class="text-gray-600 dark:text-gray-400">L2 Operations</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md p-6">
          <div class="text-3xl font-bold text-yellow-600">
            {Enum.count(@operations, &(&1.authorization_level == :L3))}
          </div>
          <div class="text-gray-600 dark:text-gray-400">L3 Operations</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-md p-6">
          <div class="text-3xl font-bold text-red-600">
            {Enum.count(@operations, &(&1.authorization_level == :L4))}
          </div>
          <div class="text-gray-600 dark:text-gray-400">L4 Operations</div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions for styling

  defp auth_level_class(:L2), do: "bg-green-100 text-green-800"
  defp auth_level_class(:L3), do: "bg-yellow-100 text-yellow-800"
  defp auth_level_class(:L4), do: "bg-red-100 text-red-800"

  defp category_class(:behavioral_influence), do: "bg-blue-100 text-blue-800"
  defp category_class(:mass_psychology), do: "bg-purple-100 text-purple-800"
  defp category_class(:cognitive_bias), do: "bg-pink-100 text-pink-800"
  defp category_class(:social_engineering), do: "bg-indigo-100 text-indigo-800"

  defp risk_class(:medium), do: "bg-yellow-100 text-yellow-800"
  defp risk_class(:high), do: "bg-orange-100 text-orange-800"
  defp risk_class(:critical), do: "bg-red-100 text-red-800"

  defp format_category(:behavioral_influence), do: "Behavioral Influence"
  defp format_category(:mass_psychology), do: "Mass Psychology"
  defp format_category(:cognitive_bias), do: "Cognitive Bias"
  defp format_category(:social_engineering), do: "Social Engineering"
end
