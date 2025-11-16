defmodule PrismaticWeb.KernelLlmDetailLive do
  @moduledoc """
  Detailed view for individual LLM backend with comprehensive metrics and management.

  Features:
  - Real-time health monitoring
  - Configuration management
  - Request history and analytics
  - Performance metrics and trends
  - Testing playground
  - Cost analytics (if applicable)
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.KernelLayout

  alias PrismaticWeb.Kernel.LLMProvider

  # Update every 10 seconds for detail view
  @update_interval 10_000

  # Valid LLM backend names for safe atom conversion
  @valid_backends ~w(openai anthropic ollama gemini together groq mistral)a

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"backend" => backend_name}, _session, socket) do
    backend_atom = safe_backend_name(backend_name)

    if connected?(socket) do
      :timer.send_interval(@update_interval, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:backend_name, backend_atom)
      |> assign(:backend_display_name, get_display_name(backend_atom))
      |> assign(:page_title, "#{get_display_name(backend_atom)} Details")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:pinging, false)
      |> assign(:test_mode, false)
      |> assign(:test_result, nil)
      |> load_backend_data()

    {:ok, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply, load_backend_data(socket)}
  end

  @impl true
  def handle_info({:ping_result, result}, socket) do
    socket = assign(socket, :pinging, false)

    socket =
      case result do
        {:ok, %{response_time_ms: time, status: :healthy}} ->
          socket
          |> put_flash(:info, "Ping successful (#{time}ms)")
          |> load_backend_data()

        {:ok, %{response_time_ms: time, status: :unhealthy, error: error}} ->
          put_flash(socket, :error, "Ping failed - #{inspect(error)} (#{time}ms)")

        {:error, reason} ->
          put_flash(socket, :error, "Ping error - #{inspect(reason)}")
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("ping_backend", _params, socket) do
    socket = assign(socket, :pinging, true)
    pid = self()
    backend = socket.assigns.backend_name

    Task.start(fn ->
      result = LLMProvider.ping_backend(backend)
      send(pid, {:ping_result, result})
    end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_test_mode", _params, socket) do
    {:noreply, assign(socket, :test_mode, !socket.assigns.test_mode)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_test", %{"prompt" => _prompt}, socket) do
    socket = put_flash(socket, :info, "Test execution not yet implemented - coming soon!")
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.kernel_layout current_tab="llm" page_title={@page_title}>
      <div class="space-y-6">
        <!-- Back Navigation -->
        <div class="flex items-center justify-between">
          <.link
            navigate="/kernel/llm"
            class="inline-flex items-center text-sm text-gray-600 hover:text-gray-900 dark:text-gray-400 dark:hover:text-white"
          >
            <.icon name="arrow-left" class="w-4 h-4 mr-2" /> Back to LLM Backends
          </.link>
        </div>
        <!-- Backend Header -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-4">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                {@backend_display_name}
              </h1>
              <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">
                Backend: {@backend_name}
              </p>
            </div>
            <div class="flex items-center space-x-3">
              <button
                phx-click="ping_backend"
                disabled={@pinging}
                class={"inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium #{if @pinging, do: "bg-gray-300 text-gray-500 cursor-not-allowed", else: "text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"}"}
              >
                <span :if={@pinging} class="mr-2">
                  <svg
                    class="animate-spin h-4 w-4"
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
                </span>
                {if @pinging, do: "Pinging...", else: "Ping Backend"}
              </button>
            </div>
          </div>

          <div :if={@backend_info} class="grid grid-cols-1 md:grid-cols-4 gap-4">
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Status</div>
              <.backend_status_badge status={@backend_info.status} />
            </div>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Configuration</div>
              <.backend_config_badge config={@backend_info.config_status} />
            </div>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Response Time</div>
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {if @backend_info.response_time_ms,
                  do: "#{@backend_info.response_time_ms}ms",
                  else: "N/A"}
              </div>
            </div>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="text-sm text-gray-600 dark:text-gray-400 mb-1">Success Rate</div>
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {if @backend_info.success_rate, do: "#{@backend_info.success_rate}%", else: "N/A"}
              </div>
            </div>
          </div>
        </div>
        <!-- Configuration Details -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Configuration
          </h2>
          <div :if={@config} class="space-y-3">
            <div :for={{key, value} <- @config} class="flex items-start">
              <dt class="w-1/3 text-sm font-medium text-gray-600 dark:text-gray-400">
                {key |> to_string() |> String.replace("_", " ") |> String.capitalize()}
              </dt>
              <dd class="w-2/3 text-sm text-gray-900 dark:text-white font-mono">
                {format_config_value(key, value)}
              </dd>
            </div>
          </div>
          <div :if={!@config} class="text-center py-8">
            <p class="text-gray-500 dark:text-gray-400">No configuration available</p>
          </div>
        </div>
        <!-- Performance Metrics -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Performance Metrics
          </h2>
          <div :if={@backend_info} class="grid grid-cols-1 md:grid-cols-3 gap-6">
            <div class="text-center">
              <div class="text-3xl font-bold text-gray-900 dark:text-white">
                {Number.Delimit.number_to_delimited(@backend_info.requests_total)}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400 mt-1">Total Requests</div>
            </div>
            <div class="text-center">
              <div class="text-3xl font-bold text-red-600 dark:text-red-400">
                {Number.Delimit.number_to_delimited(@backend_info.error_count)}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400 mt-1">Total Errors</div>
            </div>
            <div class="text-center">
              <div class="text-3xl font-bold text-gray-900 dark:text-white">
                {if @backend_info.response_time_ms,
                  do: "#{@backend_info.response_time_ms}ms",
                  else: "N/A"}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400 mt-1">Avg Response Time</div>
            </div>
          </div>
        </div>
        <!-- Test Playground -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
              Test Playground
            </h2>
            <button
              phx-click="toggle_test_mode"
              class="inline-flex items-center px-3 py-1.5 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              {if @test_mode, do: "Hide", else: "Show"} Playground
            </button>
          </div>

          <div :if={@test_mode} class="space-y-4">
            <form phx-submit="run_test" class="space-y-4">
              <div>
                <label
                  for="test-prompt"
                  class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
                >
                  Test Prompt
                </label>
                <textarea
                  id="test-prompt"
                  name="prompt"
                  rows="4"
                  class="block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
                  placeholder="Enter a test prompt to send to the LLM backend..."
                >
                </textarea>
              </div>
              <div class="flex justify-end">
                <button
                  type="submit"
                  class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500"
                >
                  Run Test
                </button>
              </div>
            </form>

            <div :if={@test_result} class="mt-4 p-4 bg-gray-50 dark:bg-gray-700 rounded-md">
              <h3 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Result:</h3>
              <pre class="text-xs text-gray-700 dark:text-gray-300 whitespace-pre-wrap">
                {@test_result}
              </pre>
            </div>
          </div>

          <div :if={!@test_mode} class="text-center py-8 text-gray-500 dark:text-gray-400">
            Click "Show Playground" to test this backend
          </div>
        </div>
        <!-- Error Log -->
        <div
          :if={@backend_info && @backend_info.last_error}
          class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6"
        >
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Last Error
          </h2>
          <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-md p-4">
            <p class="text-sm text-red-800 dark:text-red-300 font-mono">
              {@backend_info.last_error}
            </p>
            <p class="text-xs text-red-600 dark:text-red-400 mt-2">
              Last checked: {Calendar.strftime(@backend_info.last_check, "%Y-%m-%d %H:%M:%S")}
            </p>
          </div>
        </div>
      </div>
    </.kernel_layout>
    """
  end

  # Private functions

  defp safe_backend_name(backend_string) when is_binary(backend_string) do
    atom = String.to_existing_atom(backend_string)
    if atom in @valid_backends, do: atom, else: :openai
  rescue
    ArgumentError -> :openai
  end

  defp safe_backend_name(_), do: :openai

  defp load_backend_data(socket) do
    backend = socket.assigns.backend_name

    case LLMProvider.get_backend_health(backend) do
      {:ok, backend_info} ->
        config = Application.get_env(:prismatic_web, backend, [])

        socket
        |> assign(:backend_info, backend_info)
        |> assign(:config, config)
        |> assign(:loading, false)
        |> assign(:error, nil)

      {:error, error} ->
        socket
        |> assign(:backend_info, nil)
        |> assign(:config, nil)
        |> assign(:loading, false)
        |> assign(:error, error)
    end
  end

  defp get_display_name(backend) do
    case backend do
      :openai -> "OpenAI GPT"
      :anthropic -> "Anthropic Claude"
      :ollama -> "Ollama Local"
      :gemini -> "Google Gemini"
      :together -> "Together AI"
      :groq -> "Groq"
      :mistral -> "Mistral AI"
      _ -> backend |> to_string() |> String.capitalize()
    end
  end

  defp format_config_value(:api_key, value) do
    # Mask API keys for security
    if String.starts_with?(to_string(value), ["sk-", "gsk_"]) do
      String.slice(to_string(value), 0..10) <> "..." <> String.slice(to_string(value), -4..-1)
    else
      to_string(value)
    end
  end

  defp format_config_value(_key, value) when is_binary(value), do: value
  defp format_config_value(_key, value), do: inspect(value)

  defp backend_status_badge(assigns) do
    {color_class, text, icon} =
      case assigns.status do
        :healthy ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "Healthy", "check-circle"}

        :degraded ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "Degraded", "exclamation-triangle"}

        :unhealthy ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "Unhealthy", "x-circle"}

        :offline ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Offline", "minus-circle"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Unknown", "question-mark-circle"}
      end

    assigns = assign(assigns, :color_class, color_class)
    assigns = assign(assigns, :text, text)
    assigns = assign(assigns, :icon, icon)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@color_class}"}>
      <.icon name={@icon} class="w-3 h-3 mr-1" />
      {@text}
    </span>
    """
  end

  defp backend_config_badge(assigns) do
    {color_class, text, icon} =
      case assigns.config do
        :configured ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "Configured", "check-circle"}

        :missing ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "Missing", "exclamation-triangle"}

        :invalid ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "Invalid", "x-circle"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Unknown", "question-mark-circle"}
      end

    assigns = assign(assigns, :color_class, color_class)
    assigns = assign(assigns, :text, text)
    assigns = assign(assigns, :icon, icon)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@color_class}"}>
      <.icon name={@icon} class="w-3 h-3 mr-1" />
      {@text}
    </span>
    """
  end
end
