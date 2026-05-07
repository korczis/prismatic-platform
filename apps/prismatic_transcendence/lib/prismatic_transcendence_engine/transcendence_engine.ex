defmodule PrismaticTranscendenceEngine.TranscendenceEngine do
  @moduledoc """
  Core transcendence engine GenServer managing evolution lifecycle,
  autonomous mode, safety levels, and emergency controls.
  """

  use GenServer

  require Logger

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec start_evolution() :: {:ok, pid()} | {:error, term()}
  def start_evolution do
    GenServer.call(__MODULE__, :start_evolution, 5_000)
  end

  @spec pause_evolution() :: {:ok, map()} | {:error, term()}
  def pause_evolution do
    GenServer.call(__MODULE__, :pause_evolution, 5_000)
  end

  @spec stop_evolution() :: {:ok, map()} | {:error, term()}
  def stop_evolution do
    GenServer.call(__MODULE__, :stop_evolution, 5_000)
  end

  @spec get_evolution_status() :: {:ok, map()} | {:error, term()}
  def get_evolution_status do
    GenServer.call(__MODULE__, :get_evolution_status, 5_000)
  end

  @spec emergency_stop() :: {:ok, map()} | {:error, term()}
  def emergency_stop do
    GenServer.call(__MODULE__, :emergency_stop, 5_000)
  end

  @spec get_autonomous_mode() :: {:ok, boolean()} | {:error, term()}
  def get_autonomous_mode do
    GenServer.call(__MODULE__, :get_autonomous_mode, 5_000)
  end

  @spec set_autonomous_mode(boolean()) :: {:ok, boolean()} | {:error, term()}
  def set_autonomous_mode(mode) when is_boolean(mode) do
    GenServer.call(__MODULE__, {:set_autonomous_mode, mode}, 5_000)
  end

  @spec get_safety_level() :: {:ok, String.t()} | {:error, term()}
  def get_safety_level do
    GenServer.call(__MODULE__, :get_safety_level, 5_000)
  end

  @spec set_safety_level(String.t()) :: {:ok, String.t()} | {:error, term()}
  def set_safety_level(level) when level in ["strict", "moderate", "minimal"] do
    GenServer.call(__MODULE__, {:set_safety_level, level}, 5_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    state = %{
      evolution_active: false,
      evolution_strategy: nil,
      cycles_completed: 0,
      fitness_gain: 0.0,
      start_time: nil,
      autonomous_mode: false,
      safety_level: "strict",
      emergency_mode: false
    }

    Logger.debug("[TranscendenceEngine] Started")
    {:ok, state}
  end

  @impl true
  def handle_call(:start_evolution, _from, %{emergency_mode: true} = state) do
    {:reply, {:error, "Cannot start evolution during emergency mode"}, state}
  end

  def handle_call(:start_evolution, _from, %{evolution_active: true} = state) do
    {:reply, {:error, "Evolution already active"}, state}
  end

  def handle_call(:start_evolution, _from, state) do
    new_state = %{
      state
      | evolution_active: true,
        evolution_strategy: "adaptive_mutation",
        start_time: System.monotonic_time(:second)
    }

    {:reply, {:ok, self()}, new_state}
  end

  def handle_call(:pause_evolution, _from, %{evolution_active: false} = state) do
    {:reply, {:error, "No active evolution to pause"}, state}
  end

  def handle_call(:pause_evolution, _from, state) do
    new_state = %{state | evolution_active: false}
    {:reply, {:ok, %{paused: true}}, new_state}
  end

  def handle_call(:stop_evolution, _from, state) do
    new_state = %{state | evolution_active: false, evolution_strategy: nil, start_time: nil}

    {:reply, {:ok, %{stopped: true}}, new_state}
  end

  def handle_call(:get_evolution_status, _from, state) do
    elapsed =
      if state.start_time,
        do: System.monotonic_time(:second) - state.start_time,
        else: 0

    status = %{
      active: state.evolution_active,
      current_strategy: state.evolution_strategy,
      cycles_completed: state.cycles_completed,
      fitness_gain: state.fitness_gain,
      time_elapsed: elapsed,
      estimated_completion: if(state.evolution_active, do: "~2 hours", else: nil)
    }

    {:reply, {:ok, status}, state}
  end

  def handle_call(:emergency_stop, _from, state) do
    new_state = %{
      state
      | evolution_active: false,
        evolution_strategy: nil,
        emergency_mode: true,
        autonomous_mode: false
    }

    Logger.warning("[TranscendenceEngine] Emergency stop activated")
    {:reply, {:ok, %{emergency: true}}, new_state}
  end

  def handle_call(:get_autonomous_mode, _from, state) do
    {:reply, {:ok, state.autonomous_mode}, state}
  end

  def handle_call({:set_autonomous_mode, mode}, _from, %{emergency_mode: true} = state)
      when mode do
    {:reply, {:error, "Cannot enable autonomous mode during emergency"}, state}
  end

  def handle_call({:set_autonomous_mode, mode}, _from, state) do
    new_state = %{state | autonomous_mode: mode}
    {:reply, {:ok, mode}, new_state}
  end

  def handle_call(:get_safety_level, _from, state) do
    {:reply, {:ok, state.safety_level}, state}
  end

  def handle_call({:set_safety_level, level}, _from, state) do
    new_state = %{state | safety_level: level}
    {:reply, {:ok, level}, new_state}
  end
end
