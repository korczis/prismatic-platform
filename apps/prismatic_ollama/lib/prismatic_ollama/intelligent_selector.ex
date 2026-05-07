defmodule PrismaticOllama.IntelligentSelector do
  @moduledoc """
  Intelligent model selector that chooses optimal models for specific tasks.
  Uses performance metrics and task analysis to make recommendations.
  """

  use GenServer
  require Logger

  alias PrismaticOllama.Telemetry

  # GenServer callbacks

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("[IntelligentSelector] Started")

    {:ok, %{
      model_performance: %{},
      task_preferences: %{},
      last_updated: DateTime.utc_now()
    }}
  end

  # Public API

  @doc "Select best model for a given task and context"
  @spec select_model(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def select_model(task_type, context \\ %{}) do
    GenServer.call(__MODULE__, {:select_model, task_type, context}, 5_000)
  end

  @doc "Update model performance metrics"
  @spec update_performance(String.t(), map()) :: :ok
  def update_performance(model_name, metrics) do
    GenServer.cast(__MODULE__, {:update_performance, model_name, metrics})
  end

  @doc "Get current model performance data"
  @spec get_performance() :: map()
  def get_performance do
    GenServer.call(__MODULE__, :get_performance, 5_000)
  end

  # Private implementation

  @impl true
  def handle_call({:select_model, task_type, context}, _from, state) do
    result = Telemetry.span([:prismatic_ollama, :selector, :select], %{task_type: task_type}, fn ->
      select_optimal_model(task_type, context, state)
    end)

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_performance, _from, state) do
    {:reply, state.model_performance, state}
  end

  @impl true
  def handle_cast({:update_performance, model_name, metrics}, state) do
    new_performance = Map.put(state.model_performance, model_name, metrics)
    new_state = %{state |
      model_performance: new_performance,
      last_updated: DateTime.utc_now()
    }

    {:noreply, new_state}
  end

  defp select_optimal_model(task_type, _context, _state) do
    # Default selection logic - can be enhanced with ML models
    default_model = Application.get_env(:prismatic_ollama, :default_model, "qwen2.5-coder:7b")

    case task_type do
      "code" -> {:ok, "qwen2.5-coder:7b"}
      "chat" -> {:ok, "llama3:8b"}
      "embedding" -> {:ok, "bge-m3"}
      _ -> {:ok, default_model}
    end
  end
end
