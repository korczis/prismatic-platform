defmodule PrismaticWeb.LLM.ModelSelectorLive do
  @moduledoc """
  LiveView component for intelligent LLM model selection.

  Provides an interactive interface for:
  - Browsing available models by provider and capability
  - Automatic task-optimized model selection
  - Real-time cost and performance indicators
  - Token pool status monitoring
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.LLM.IntelligentRouter
  alias PrismaticWeb.LLM.TokenPool

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to token pool updates if connected
    if connected?(socket) do
      :timer.send_interval(5_000, self(), :refresh_status)
    end

    models = IntelligentRouter.list_models()
    pool_status = safe_get_pool_status()

    {:ok,
     assign(socket,
       models: models,
       pool_status: pool_status,
       selected_model: nil,
       selected_task: :chat,
       recommended_models: IntelligentRouter.recommend_models(:chat),
       test_prompt: "",
       test_result: nil,
       loading: false,
       error: nil
     )}
  end

  @impl true
  def handle_info(:refresh_status, socket) do
    pool_status = safe_get_pool_status()
    {:noreply, assign(socket, pool_status: pool_status)}
  end

  @impl true
  def handle_info({:run_test, model_id, prompt}, socket) do
    alias PrismaticWeb.LLM.Providers.OpenRouterAdapter

    messages = [%{role: :user, content: prompt}]
    opts = %{model: model_id, stream?: false, params: %{max_tokens: 500}}

    result =
      case OpenRouterAdapter.chat(messages, opts) do
        {:ok, response} ->
          %{
            success: true,
            content: response.content,
            model: response.model,
            usage: response.usage,
            latency_ms: System.monotonic_time(:millisecond)
          }

        {:error, error} ->
          %{
            success: false,
            error: inspect(error)
          }
      end

    {:noreply, assign(socket, loading: false, test_result: result)}
  end

  @impl true
  def handle_event("select_task", %{"task" => task}, socket) do
    task_atom = String.to_existing_atom(task)
    recommended = IntelligentRouter.recommend_models(task_atom)

    {:noreply,
     assign(socket,
       selected_task: task_atom,
       recommended_models: recommended,
       selected_model: nil
     )}
  end

  @impl true
  def handle_event("select_model", %{"model" => model_id}, socket) do
    {:noreply, assign(socket, selected_model: model_id)}
  end

  @impl true
  def handle_event("auto_select", _params, socket) do
    case IntelligentRouter.route(socket.assigns.selected_task, "") do
      {:ok, model_id, _provider} ->
        {:noreply, assign(socket, selected_model: model_id)}

      {:error, reason} ->
        {:noreply, assign(socket, error: "Auto-select failed: #{reason}")}
    end
  end

  @impl true
  def handle_event("update_prompt", %{"prompt" => prompt}, socket) do
    {:noreply, assign(socket, test_prompt: prompt)}
  end

  @impl true
  def handle_event("test_model", _params, socket) do
    if socket.assigns.selected_model && socket.assigns.test_prompt != "" do
      send(self(), {:run_test, socket.assigns.selected_model, socket.assigns.test_prompt})
      {:noreply, assign(socket, loading: true, test_result: nil, error: nil)}
    else
      {:noreply, assign(socket, error: "Please select a model and enter a prompt")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-6xl mx-auto">
      <div class="mb-8">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white mb-2">
          LLM Model Selector
        </h1>
        <p class="text-gray-600 dark:text-gray-400">
          Intelligent model routing powered by OpenRouter ($50 credit available)
        </p>
      </div>

      <!-- Token Pool Status -->
      <div class="mb-6 p-4 bg-gray-50 dark:bg-gray-800 rounded-lg">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
          Token Pool Status
        </h2>
        <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600">
              <%= @pool_status[:strategy] || "N/A" %>
            </div>
            <div class="text-sm text-gray-500">Strategy</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600">
              <%= get_in(@pool_status, [:openrouter, :active]) || 0 %>
            </div>
            <div class="text-sm text-gray-500">Active Accounts</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600">
              <%= length(@models) %>
            </div>
            <div class="text-sm text-gray-500">Available Models</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-orange-600">
              <%= @pool_status[:uptime_seconds] || 0 %>s
            </div>
            <div class="text-sm text-gray-500">Uptime</div>
          </div>
        </div>
      </div>

      <!-- Task Selection -->
      <div class="mb-6">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
          1. Select Task Type
        </h2>
        <div class="flex flex-wrap gap-2">
          <%= for task <- [:osint, :coding, :analysis, :creative, :chat, :summarization, :translation] do %>
            <button
              phx-click="select_task"
              phx-value-task={task}
              class={"px-4 py-2 rounded-lg font-medium transition-colors #{if @selected_task == task, do: "bg-blue-600 text-white", else: "bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300 hover:bg-gray-300 dark:hover:bg-gray-600"}"}
            >
              <%= task_label(task) %>
            </button>
          <% end %>
        </div>
      </div>

      <!-- Recommended Models -->
      <div class="mb-6">
        <div class="flex justify-between items-center mb-3">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
            2. Select Model (Recommended for <%= @selected_task %>)
          </h2>
          <button
            phx-click="auto_select"
            class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
          >
            Auto-Select Best
          </button>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <%= for model <- @recommended_models do %>
            <div
              phx-click="select_model"
              phx-value-model={model.id}
              class={"p-4 rounded-lg border-2 cursor-pointer transition-all #{if @selected_model == model.id, do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20", else: "border-gray-200 dark:border-gray-700 hover:border-blue-300"}"}
            >
              <div class="flex justify-between items-start mb-2">
                <h3 class="font-semibold text-gray-900 dark:text-white">
                  <%= model.id %>
                </h3>
                <span class={"px-2 py-1 text-xs rounded #{quality_badge_class(model.quality)}"}>
                  <%= model.quality %>
                </span>
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400 space-y-1">
                <div class="flex justify-between">
                  <span>Input:</span>
                  <span class="font-mono">$<%= format_cost(model.cost_per_1k_input) %>/1K</span>
                </div>
                <div class="flex justify-between">
                  <span>Output:</span>
                  <span class="font-mono">$<%= format_cost(model.cost_per_1k_output) %>/1K</span>
                </div>
                <div class="flex justify-between">
                  <span>Context:</span>
                  <span class="font-mono"><%= format_context(model.context_window) %></span>
                </div>
                <div class="flex justify-between">
                  <span>Speed:</span>
                  <span class={"font-medium #{speed_color(model.speed)}"}><%= model.speed %></span>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>

      <!-- Test Area -->
      <div class="mb-6 p-4 bg-gray-50 dark:bg-gray-800 rounded-lg">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
          3. Test Selected Model
        </h2>

        <%= if @selected_model do %>
          <div class="mb-4">
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Test Prompt
            </label>
            <textarea
              phx-change="update_prompt"
              name="prompt"
              rows="3"
              class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
              placeholder="Enter a test prompt to verify the model works..."
            ><%= @test_prompt %></textarea>
          </div>

          <button
            phx-click="test_model"
            disabled={@loading}
            class={"px-6 py-2 rounded-lg font-medium transition-colors #{if @loading, do: "bg-gray-400 cursor-not-allowed", else: "bg-blue-600 hover:bg-blue-700 text-white"}"}
          >
            <%= if @loading, do: "Testing...", else: "Test Model" %>
          </button>

          <%= if @test_result do %>
            <div class={"mt-4 p-4 rounded-lg #{if @test_result.success, do: "bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-800", else: "bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800"}"}>
              <%= if @test_result.success do %>
                <div class="text-sm text-gray-600 dark:text-gray-400 mb-2">
                  <span class="font-medium">Model:</span> <%= @test_result.model %>
                  <span class="ml-4 font-medium">Tokens:</span> <%= @test_result.usage["total_tokens"] || "N/A" %>
                </div>
                <div class="text-gray-900 dark:text-white whitespace-pre-wrap">
                  <%= @test_result.content %>
                </div>
              <% else %>
                <div class="text-red-600 dark:text-red-400">
                  <span class="font-medium">Error:</span> <%= @test_result.error %>
                </div>
              <% end %>
            </div>
          <% end %>
        <% else %>
          <p class="text-gray-500 dark:text-gray-400">
            Select a model above to test it
          </p>
        <% end %>
      </div>

      <!-- Error Display -->
      <%= if @error do %>
        <div class="p-4 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg text-red-600 dark:text-red-400">
          <%= @error %>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions

  defp safe_get_pool_status do
    try do
      TokenPool.status()
    rescue
      _ -> %{strategy: "not_started", uptime_seconds: 0}
    catch
      :exit, _ -> %{strategy: "not_started", uptime_seconds: 0}
    end
  end

  defp task_label(:osint), do: "OSINT"
  defp task_label(:coding), do: "Coding"
  defp task_label(:analysis), do: "Analysis"
  defp task_label(:creative), do: "Creative"
  defp task_label(:chat), do: "Chat"
  defp task_label(:summarization), do: "Summary"
  defp task_label(:translation), do: "Translation"

  defp quality_badge_class(:premium), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
  defp quality_badge_class(:standard), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp quality_badge_class(:economy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp speed_color(:fast), do: "text-green-600"
  defp speed_color(:medium), do: "text-yellow-600"
  defp speed_color(:slow), do: "text-red-600"

  defp format_cost(cost) when is_float(cost), do: :erlang.float_to_binary(cost, decimals: 5)
  defp format_cost(_), do: "N/A"

  defp format_context(window) when is_integer(window) and window >= 1000 do
    "#{div(window, 1000)}K"
  end
  defp format_context(window), do: "#{window}"
end
