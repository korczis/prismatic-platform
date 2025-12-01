defmodule PrismaticWeb.LlmComparisonLive do
  @moduledoc """
  LLM Multi-Model Comparison Dashboard.

  Provides side-by-side comparison of responses from multiple LLM providers
  (Ollama, LM Studio) with real-time health monitoring and performance metrics.

  ## Features

  - **Multi-Provider Input**: Single prompt sent to multiple providers
  - **Real-time Streaming**: Live response display from each provider
  - **Performance Metrics**: Response time, token count, latency comparison
  - **Health Integration**: Circuit breaker status and provider health
  - **Comparison Tools**: Side-by-side diff, export capabilities

  ## Usage

      # Navigate to /kernel/llm/comparison
      # Enter prompt, select providers, click "Compare"
      # View side-by-side results with performance metrics

  ## Architecture

  - Uses `PrismaticWeb.LLM.Client` for unified backend access
  - Integrates circuit breaker for reliability
  - Real-time updates via Phoenix PubSub
  - Telemetry instrumentation for observability
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.LLM.Client, as: LLMClient
  alias PrismaticWeb.LLM.Client.CircuitBreaker

  require Logger

  @providers [:ollama, :lmstudio]
  @update_interval 5_000
  @default_timeout 30_000

  # LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to health updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:health")

      # Schedule periodic health checks
      :timer.send_interval(@update_interval, self(), :update_health)
    end

    socket =
      socket
      |> assign(:page_title, "LLM Comparison Dashboard")
      |> assign(:prompt, "")
      |> assign(:selected_providers, [:ollama, :lmstudio])
      |> assign(:responses, %{})
      |> assign(:metrics, %{})
      |> assign(:health_status, %{})
      |> assign(:comparing, false)
      |> assign(:error, nil)
      |> load_health_status()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_prompt", %{"prompt" => prompt}, socket) do
    {:noreply, assign(socket, :prompt, prompt)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_provider", %{"provider" => provider_str}, socket) do
    provider = String.to_existing_atom(provider_str)
    selected = socket.assigns.selected_providers

    updated_providers =
      if provider in selected do
        List.delete(selected, provider)
      else
        [provider | selected]
      end

    {:noreply, assign(socket, :selected_providers, updated_providers)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("compare", _params, socket) do
    prompt = socket.assigns.prompt

    cond do
      String.trim(prompt) == "" ->
        {:noreply, put_flash(socket, :error, "Please enter a prompt")}

      Enum.empty?(socket.assigns.selected_providers) ->
        {:noreply, put_flash(socket, :error, "Please select at least one provider")}

      true ->
        socket =
          socket
          |> assign(:comparing, true)
          |> assign(:responses, %{})
          |> assign(:metrics, %{})
          |> assign(:error, nil)
          |> clear_flash()

        # Execute async comparison
        send(self(), {:execute_comparison, prompt, socket.assigns.selected_providers})

        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_results", _params, socket) do
    {:noreply,
     socket
     |> assign(:responses, %{})
     |> assign(:metrics, %{})
     |> assign(:comparing, false)
     |> assign(:error, nil)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_results", _params, socket) do
    export_data = %{
      exported_at: DateTime.truncate(DateTime.utc_now(), :second),
      prompt: socket.assigns.prompt,
      providers: socket.assigns.selected_providers,
      responses: socket.assigns.responses,
      metrics: socket.assigns.metrics,
      health_status: socket.assigns.health_status
    }

    socket =
      socket
      |> push_event("download_export", %{
        data: Jason.encode!(export_data, pretty: true),
        filename: "llm-comparison-#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json",
        mime_type: "application/json"
      })
      |> put_flash(:info, "Exporting comparison results...")

    {:noreply, socket}
  end

  # Info Handlers

  @impl true
  def handle_info(:update_health, socket) do
    {:noreply, load_health_status(socket)}
  end

  @impl true
  def handle_info({:execute_comparison, prompt, providers}, socket) do
    # Start telemetry span
    start_time = System.monotonic_time(:millisecond)

    :telemetry.execute(
      [:app, :llm, :comparison, :start],
      %{provider_count: length(providers)},
      %{prompt_length: String.length(prompt)}
    )

    # Execute parallel requests to all providers
    tasks =
      for provider <- providers do
        Task.async(fn ->
          provider_start = System.monotonic_time(:millisecond)

          result =
            LLMClient.ask(prompt,
              backend: provider,
              timeout: @default_timeout
            )

          duration = System.monotonic_time(:millisecond) - provider_start

          {provider, result, duration}
        end)
      end

    # Collect results with timeout
    results =
      tasks
      |> Task.await_many(@default_timeout + 5_000)
      |> Map.new(fn {provider, result, duration} ->
        {provider, {result, duration}}
      end)

    total_duration = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:app, :llm, :comparison, :stop],
      %{duration: total_duration},
      %{provider_count: length(providers)}
    )

    # Process results
    {responses, metrics} = process_comparison_results(results)

    socket =
      socket
      |> assign(:responses, responses)
      |> assign(:metrics, metrics)
      |> assign(:comparing, false)

    {:noreply, socket}
  rescue
    error ->
      Logger.error("Comparison failed: #{inspect(error)}")

      {:noreply,
       socket
       |> assign(:comparing, false)
       |> put_flash(:error, "Comparison failed: #{Exception.message(error)}")}
  end

  @impl true
  def handle_info({:health_update, provider, status}, socket) do
    health_status = Map.put(socket.assigns.health_status, provider, status)
    {:noreply, assign(socket, :health_status, health_status)}
  end

  # Private Functions

  defp load_health_status(socket) do
    health_status =
      Map.new(@providers, fn provider ->
        status = get_provider_health(provider)
        {provider, status}
      end)

    assign(socket, :health_status, health_status)
  end

  defp get_provider_health(provider) do
    circuit_state = CircuitBreaker.get_state(provider)

    health_check_result =
      case LLMClient.health_check(provider) do
        :ok -> :healthy
        {:error, _reason} -> :unhealthy
      end

    %{
      circuit_breaker: circuit_state,
      health_check: health_check_result,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp process_comparison_results(results) do
    responses =
      Map.new(results, fn {provider, {result, _duration}} ->
        response =
          case result do
            {:ok, text} -> %{status: :success, text: text}
            {:error, reason} -> %{status: :error, error: format_error(reason)}
          end

        {provider, response}
      end)

    metrics =
      Map.new(results, fn {provider, {result, duration}} ->
        metric = %{
          duration_ms: duration,
          status: if(match?({:ok, _}, result), do: :success, else: :error),
          response_length: calculate_response_length(result),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        {provider, metric}
      end)

    {responses, metrics}
  end

  defp calculate_response_length({:ok, text}), do: String.length(text)
  defp calculate_response_length(_), do: 0

  defp format_error(:backend_not_configured), do: "Backend not configured"
  defp format_error(:circuit_open), do: "Circuit breaker open (backend failing)"
  defp format_error(:connection_refused), do: "Connection refused - is the backend running?"
  defp format_error(:timeout), do: "Request timeout"
  defp format_error(:model_not_found), do: "Model not found"
  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason)

  defp provider_display_name(:ollama), do: "Ollama"
  defp provider_display_name(:lmstudio), do: "LM Studio"

  defp health_badge_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp health_badge_class(:unhealthy), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp health_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp circuit_state_badge_class(:closed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp circuit_state_badge_class(:open), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp circuit_state_badge_class(:half_open),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_icon(:success), do: "hero-check-circle"
  defp status_icon(:error), do: "hero-x-circle"
  defp status_icon(_), do: "hero-question-mark-circle"

  defp status_color(:success), do: "text-green-600 dark:text-green-400"
  defp status_color(:error), do: "text-red-600 dark:text-red-400"
  defp status_color(_), do: "text-gray-600 dark:text-gray-400"

  # Template Helper Functions (available in .heex)
  @spec render_provider_status(term()) :: term()
  def render_provider_status(assigns) do
    ~H"""
    <div class="flex items-center gap-2">
      <span class={"inline-flex items-center rounded-md px-2 py-1 text-xs font-medium ring-1 ring-inset #{health_badge_class(@health.health_check)}"}>
        <%= if @health.health_check == :healthy do %>
          <.icon name="hero-check-circle-solid" class="w-3 h-3 mr-1" />
        <% else %>
          <.icon name="hero-x-circle-solid" class="w-3 h-3 mr-1" />
        <% end %>
        {@health.health_check}
      </span>
      <span class={"inline-flex items-center rounded-md px-2 py-1 text-xs font-medium ring-1 ring-inset #{circuit_state_badge_class(@health.circuit_breaker)}"}>
        Circuit: {@health.circuit_breaker}
      </span>
    </div>
    """
  end
end
