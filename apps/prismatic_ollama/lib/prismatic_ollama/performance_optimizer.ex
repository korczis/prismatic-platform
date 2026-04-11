defmodule PrismaticOllama.PerformanceOptimizer do
  @moduledoc """
  Performance optimization service for Ollama models.
  Monitors model performance and provides optimization suggestions.
  """

  use GenServer

  alias PrismaticOllama.Telemetry

  require Logger

  # GenServer callbacks

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("[PerformanceOptimizer] Started")

    schedule_optimization_check()

    {:ok,
     %{
       optimizations: [],
       last_check: DateTime.utc_now(),
       gpu_acceleration: false,
       warmed_models: MapSet.new()
     }}
  end

  @impl true
  def handle_info(:optimization_check, state) do
    Telemetry.span([:prismatic_ollama, :optimizer, :check], %{}, fn ->
      run_optimization_check()
      schedule_optimization_check()
    end)

    {:noreply, %{state | last_check: DateTime.utc_now()}}
  end

  # Public API

  @doc "Get current optimization suggestions"
  @spec get_optimizations() :: list()
  def get_optimizations do
    GenServer.call(__MODULE__, :get_optimizations, 15_000)
  end

  @doc "Run manual optimization check"
  @spec run_optimization() :: :ok
  def run_optimization do
    GenServer.cast(__MODULE__, :run_optimization)
  end

  @doc "Optimized chat function that may apply performance enhancements"
  @spec optimized_chat(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def optimized_chat(prompt, opts \\ []) do
    # For now, delegate directly to the regular chat function
    # Future optimization: model caching, request batching, etc.
    case PrismaticOllama.Chat.chat(prompt, opts) do
      {:ok, response} ->
        # Add performance metadata
        enhanced_response =
          response
          |> Map.put(:cache_hit, false)
          |> Map.put(:optimization_applied, false)
          |> Map.put(:gpu_accelerated, false)

        {:ok, enhanced_response}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Warm up a specific model to improve response times"
  @spec warm_up_model(String.t()) :: :ok | {:error, term()}
  def warm_up_model(model_name) when is_binary(model_name) do
    # For now, just run a simple health check style operation
    # Future optimization: send a small prompt to pre-load the model
    case PrismaticOllama.list_models() do
      {:ok, models} ->
        if Enum.any?(models, &(&1.name == model_name)) do
          :ok
        else
          {:error, "Model #{model_name} not found"}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Get performance status of the optimizer"
  @spec get_performance_status() :: map()
  def get_performance_status do
    GenServer.call(__MODULE__, :get_performance_status, 15_000)
  end

  @doc "Configure GPU acceleration setting"
  @spec configure_gpu_acceleration(boolean()) :: :ok
  def configure_gpu_acceleration(enabled) when is_boolean(enabled) do
    GenServer.cast(__MODULE__, {:configure_gpu, enabled})
  end

  # Private implementation

  defp schedule_optimization_check do
    # Check every minute
    Process.send_after(self(), :optimization_check, 60_000)
  end

  defp run_optimization_check do
    Logger.debug("[PerformanceOptimizer] Running optimization check")
    # Placeholder for actual optimization logic
    :ok
  end

  @impl true
  def handle_call(:get_optimizations, _from, state) do
    {:reply, state.optimizations, state}
  end

  @impl true
  def handle_call(:get_performance_status, _from, state) do
    status = %{
      gpu_enabled: state.gpu_acceleration,
      gpu_acceleration: state.gpu_acceleration,
      warm_models: MapSet.to_list(state.warmed_models),
      warmed_models: MapSet.to_list(state.warmed_models),
      last_optimization_check: state.last_check,
      active_optimizations: length(state.optimizations),
      circuit_breaker_state: :closed,
      cache_size: 0,
      metrics: %{
        total_requests: 0,
        cache_hits: 0,
        optimization_applied: 0
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast(:run_optimization, state) do
    run_optimization_check()
    {:noreply, state}
  end

  @impl true
  def handle_cast({:configure_gpu, enabled}, state) do
    Logger.info("[PerformanceOptimizer] GPU acceleration #{if enabled, do: "enabled", else: "disabled"}")
    {:noreply, %{state | gpu_acceleration: enabled}}
  end
end
