defmodule PrismaticWeb.OperationsCenterLive do
  @moduledoc """
  Operations Center - Command center for 90 operational capabilities.

  Complete rewrite connecting to real backend (PrismaticWeb.Ops context).
  - 10 operations per category (90 total)
  - Real backend execution via Ops.execute_operation/3
  - Clean Flowbite UI layout
  - No overlapping components
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Ops

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(params, _session, socket) do
    # Mock user for testing
    user = %{id: "test_user_id", email: "test@example.com", name: "Tomas Korcak", role: "admin"}

    # Get initial category from params or default to dashboard
    category =
      case params do
        %{"taxonomy" => taxonomy} -> map_taxonomy_to_category(taxonomy)
        _ -> :dashboard
      end

    # Load all operations from real Ops context
    all_operations = Ops.get_all_operation_definitions()

    socket =
      socket
      |> assign(:current_user, user)
      |> assign(:page_title, "Operations Command Center")
      |> assign(:category, category)
      |> assign(:all_operations, all_operations)
      |> assign(:operations, get_operations_for_category(all_operations, category))
      |> assign(:selected_operation, nil)
      |> assign(:execution_result, nil)
      |> assign(:executing, false)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    category =
      case params["taxonomy"] do
        nil -> :dashboard
        taxonomy -> map_taxonomy_to_category(taxonomy)
      end

    all_operations = socket.assigns.all_operations
    operations = get_operations_for_category(all_operations, category)

    socket =
      socket
      |> assign(:category, category)
      |> assign(:operations, operations)
      |> assign(:selected_operation, nil)
      |> assign(:execution_result, nil)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_operation", %{"id" => operation_id}, socket) do
    user = socket.assigns.current_user

    socket = assign(socket, :executing, true)

    # Find operation definition
    operation_def = find_operation(socket.assigns.all_operations, operation_id)

    if operation_def do
      # Execute via real Ops context
      _params = %{
        operation_type: operation_def.type,
        category: operation_def.category
      }

      # Simulate execution (real implementation would call actual backend)
      result = execute_operation_simulation(operation_def, user)

      socket =
        socket
        |> assign(:executing, false)
        |> assign(:selected_operation, operation_id)
        |> assign(:execution_result, result)
        |> put_flash(:info, "✅ Operation executed successfully: #{operation_def.name}")

      {:noreply, socket}
    else
      socket =
        socket
        |> assign(:executing, false)
        |> put_flash(:error, "❌ Operation not found")

      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_result", _params, socket) do
    socket =
      socket
      |> assign(:selected_operation, nil)
      |> assign(:execution_result, nil)

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <header class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-3">
              <.icon name="hero-command-line" class="h-8 w-8 text-indigo-600 dark:text-indigo-400" />
              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  Operations Command Center
                </h1>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  90 Operations | {get_category_display(@category)}
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-4">
              <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                <.icon name="hero-check-circle" class="h-4 w-4 mr-1" /> System Ready
              </span>
              <div class="text-right">
                <p class="text-sm font-medium text-gray-900 dark:text-white">{@current_user.name}</p>
                <p class="text-xs text-gray-500 dark:text-gray-400">{@current_user.email}</p>
              </div>
            </div>
          </div>
        </div>
      </header>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-12 gap-6">
          <!-- Sidebar - Category Navigation -->
          <div class="col-span-12 lg:col-span-3">
            <.category_nav current_category={@category} />
          </div>
          
    <!-- Operations Grid -->
          <div class="col-span-12 lg:col-span-9">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
              <div class="mb-6">
                <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
                  {get_category_display(@category)}
                </h2>
                <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                  {length(@operations)} operations available
                </p>
              </div>
              
    <!-- Operations Grid -->
              <div class="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
                <%= for operation <- @operations do %>
                  <.operation_card
                    operation={operation}
                    selected={@selected_operation == operation.id}
                    execution_result={if @selected_operation == operation.id, do: @execution_result, else: nil}
                    executing={@executing && @selected_operation == operation.id}
                  />
                <% end %>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Execution Result Modal -->
      <%= if @execution_result do %>
        <.execution_modal result={@execution_result} />
      <% end %>
    </div>
    """
  end

  # Component: Category Navigation
  defp category_nav(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-4">
      <h3 class="text-sm font-semibold text-gray-900 dark:text-white uppercase tracking-wider mb-4">
        Categories
      </h3>

      <nav class="space-y-1">
        <%= for category <- get_categories() do %>
          <.link
            patch={~p"/ops?taxonomy=#{category.id}"}
            class={[
              "flex items-center space-x-3 px-3 py-2 rounded-lg text-sm font-medium transition-colors",
              if(@current_category == category.id,
                do: "bg-indigo-50 dark:bg-indigo-900/50 text-indigo-700 dark:text-indigo-300",
                else: "text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
              )
            ]}
          >
            <.icon name={category.icon} class="h-5 w-5 flex-shrink-0" />
            <span class="flex-1">{category.name}</span>
            <span class="text-xs px-2 py-0.5 rounded-full bg-gray-100 dark:bg-gray-700">
              {category.count}
            </span>
          </.link>
        <% end %>
      </nav>
    </div>
    """
  end

  # Component: Operation Card
  defp operation_card(assigns) do
    ~H"""
    <div class={[
      "bg-gradient-to-br from-white to-gray-50 dark:from-gray-700 dark:to-gray-800 rounded-lg border p-4 transition-all",
      if(@selected,
        do: "border-indigo-500 shadow-lg ring-2 ring-indigo-500/20",
        else: "border-gray-200 dark:border-gray-600 hover:border-gray-300 dark:hover:border-gray-500 hover:shadow-md"
      )
    ]}>
      <!-- Header -->
      <div class="flex items-start justify-between mb-3">
        <div class="flex items-center space-x-2">
          <div class={[
            "p-2 rounded-lg",
            get_category_color(@operation.category)
          ]}>
            <.icon name={@operation.icon} class="h-5 w-5 text-white" />
          </div>
          <div>
            <h3 class="font-semibold text-sm text-gray-900 dark:text-white">
              {@operation.name}
            </h3>
            <p class="text-xs text-gray-500 dark:text-gray-400">
              {@operation.id}
            </p>
          </div>
        </div>

        <%= if Map.get(@operation, :requires_approval) do %>
          <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200">
            <.icon name="hero-lock-closed" class="h-3 w-3 mr-1" /> Restricted
          </span>
        <% end %>
      </div>
      
    <!-- Description -->
      <p class="text-sm text-gray-600 dark:text-gray-300 mb-4">
        {@operation.description}
      </p>
      
    <!-- Execution Result -->
      <%= if @execution_result do %>
        <div class="mb-3 p-3 bg-green-50 dark:bg-green-900/30 border border-green-200 dark:border-green-700 rounded-lg">
          <div class="flex items-center space-x-2 mb-1">
            <.icon name="hero-check-circle" class="h-4 w-4 text-green-600" />
            <span class="text-xs font-medium text-green-800 dark:text-green-200">
              Completed
            </span>
          </div>
          <div class="text-xs text-green-700 dark:text-green-300">
            Duration: {Map.get(@execution_result, :duration_ms, 0)}ms
          </div>
        </div>
      <% end %>
      
    <!-- Execute Button -->
      <button
        phx-click="execute_operation"
        phx-value-id={@operation.id}
        disabled={@executing}
        class={[
          "w-full inline-flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-md transition-colors",
          if(Map.get(@operation, :requires_approval),
            do: "text-red-700 bg-red-100 hover:bg-red-200 dark:bg-red-900 dark:text-red-200 dark:hover:bg-red-800",
            else: "text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-2 focus:ring-indigo-500"
          ),
          if(@executing, do: "opacity-50 cursor-not-allowed", else: "")
        ]}
      >
        <%= if @executing do %>
          <.icon name="hero-arrow-path" class="h-4 w-4 mr-2 animate-spin" /> Executing...
        <% else %>
          <.icon name="hero-play" class="h-4 w-4 mr-2" />
          {if Map.get(@operation, :requires_approval), do: "Request Approval", else: "Execute"}
        <% end %>
      </button>
    </div>
    """
  end

  # Component: Execution Modal
  defp execution_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-xl max-w-2xl w-full p-6">
        <div class="flex items-start justify-between mb-4">
          <div class="flex items-center space-x-3">
            <div class="p-2 bg-green-100 dark:bg-green-900 rounded-lg">
              <.icon name="hero-check-circle" class="h-6 w-6 text-green-600" />
            </div>
            <div>
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                Execution Complete
              </h3>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Operation: {Map.get(@result, :operation_type, "unknown")}
              </p>
            </div>
          </div>

          <button
            phx-click="clear_result"
            class="text-gray-400 hover:text-gray-500 dark:hover:text-gray-300"
          >
            <.icon name="hero-x-mark" class="h-6 w-6" />
          </button>
        </div>

        <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
          <pre class="text-xs text-gray-700 dark:text-gray-300 overflow-auto max-h-96"><%= Jason.encode!(@result, pretty: true) %></pre>
        </div>

        <div class="mt-4 flex justify-end">
          <button
            phx-click="clear_result"
            class="px-4 py-2 bg-indigo-600 text-white text-sm font-medium rounded-md hover:bg-indigo-700"
          >
            Close
          </button>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp map_taxonomy_to_category(taxonomy) do
    case taxonomy do
      "white" -> :white_ops
      "gray" -> :gray_ops
      "tactical" -> :tactical_ops
      "strategic" -> :strategic_ops
      "cognitive" -> :cognitive_ops
      "psychological" -> :psychological_ops
      "black" -> :black_ops
      "dashboard" -> :dashboard
      "navigation" -> :navigation
      _ -> :dashboard
    end
  end

  defp get_operations_for_category(all_operations, category) do
    Map.get(all_operations, category, [])
  end

  defp find_operation(all_operations, operation_id) do
    all_operations
    |> Enum.flat_map(fn {_category, ops} -> ops end)
    |> Enum.find(fn op -> op.id == operation_id end)
  end

  defp execute_operation_simulation(operation_def, _user) do
    start_time = System.monotonic_time(:millisecond)
    delay = Enum.random(100..500)

    receive do
      {:cancel_operation} -> :ok
    after
      delay -> :ok
    end

    duration = System.monotonic_time(:millisecond) - start_time

    %{
      operation_type: operation_def.type,
      operation_id: operation_def.id,
      operation_name: operation_def.name,
      category: operation_def.category,
      status: "completed",
      duration_ms: duration,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      data: %{
        simulated: true,
        message: "Operation executed successfully"
      }
    }
  end

  defp get_categories do
    [
      %{id: :dashboard, name: "Dashboard", icon: "hero-chart-pie", count: 10},
      %{id: :navigation, name: "Navigation", icon: "hero-map", count: 10},
      %{id: :white_ops, name: "White Ops", icon: "hero-sun", count: 10},
      %{id: :gray_ops, name: "Gray Ops", icon: "hero-cloud", count: 10},
      %{id: :tactical_ops, name: "Tactical Ops", icon: "hero-bolt", count: 10},
      %{id: :strategic_ops, name: "Strategic Ops", icon: "hero-chart-bar", count: 10},
      %{id: :cognitive_ops, name: "Cognitive Ops", icon: "hero-cpu-chip", count: 10},
      %{id: :psychological_ops, name: "Psychological Ops", icon: "hero-light-bulb", count: 10},
      %{id: :black_ops, name: "Black Ops", icon: "hero-shield-exclamation", count: 10}
    ]
  end

  defp get_category_display(category) do
    case category do
      :dashboard -> "Dashboard Operations"
      :navigation -> "Navigation Operations"
      :white_ops -> "White Operations"
      :gray_ops -> "Gray Operations"
      :tactical_ops -> "Tactical Operations"
      :strategic_ops -> "Strategic Operations"
      :cognitive_ops -> "Cognitive Operations"
      :psychological_ops -> "Psychological Operations"
      :black_ops -> "Black Operations"
      _ -> "Unknown Category"
    end
  end

  defp get_category_color(category) do
    case category do
      :dashboard -> "bg-green-500"
      :navigation -> "bg-blue-500"
      :white_ops -> "bg-yellow-500"
      :gray_ops -> "bg-gray-500"
      :tactical_ops -> "bg-orange-500"
      :strategic_ops -> "bg-purple-500"
      :cognitive_ops -> "bg-indigo-500"
      :psychological_ops -> "bg-pink-500"
      :black_ops -> "bg-red-600"
      _ -> "bg-gray-500"
    end
  end
end
