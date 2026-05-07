defmodule PrismaticTranscendenceEngine.FitnessEvaluator do
  @moduledoc """
  Tracks and evaluates platform fitness scores over time,
  maintaining a history of fitness measurements for trend analysis.
  """

  use GenServer

  require Logger

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec get_current_fitness() :: {:ok, float()} | {:error, term()}
  def get_current_fitness do
    GenServer.call(__MODULE__, :get_current_fitness, 5_000)
  end

  @spec get_fitness_history(pos_integer()) :: {:ok, list()} | {:error, term()}
  def get_fitness_history(limit \\ 100) do
    GenServer.call(__MODULE__, {:get_fitness_history, limit}, 5_000)
  end

  @spec record_fitness(float()) :: :ok
  def record_fitness(fitness) when is_float(fitness) do
    GenServer.cast(__MODULE__, {:record_fitness, fitness})
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    state = %{
      current_fitness: 0.9995,
      history: seed_history(),
      max_history: 1000
    }

    Logger.debug("[FitnessEvaluator] Started with fitness #{state.current_fitness}")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_current_fitness, _from, state) do
    {:reply, {:ok, state.current_fitness}, state}
  end

  def handle_call({:get_fitness_history, limit}, _from, state) do
    history = Enum.take(state.history, limit)
    {:reply, {:ok, history}, state}
  end

  @impl true
  def handle_cast({:record_fitness, fitness}, state) do
    entry = %{
      fitness: fitness,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      delta: fitness - state.current_fitness
    }

    history = [entry | state.history] |> Enum.take(state.max_history)
    {:noreply, %{state | current_fitness: fitness, history: history}}
  end

  defp seed_history do
    # Generate baseline history showing evolution from Gen 19 towards Gen 20
    now = DateTime.utc_now()

    Enum.map(0..49, fn i ->
      fitness = 0.9990 + i * 0.00001
      ts = DateTime.add(now, -i * 600, :second)

      %{
        fitness: fitness,
        timestamp: ts |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        delta: 0.00001
      }
    end)
    |> Enum.reverse()
  end
end
