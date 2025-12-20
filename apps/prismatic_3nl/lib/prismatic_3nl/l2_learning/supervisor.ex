defmodule Prismatic3NL.L2Learning.Supervisor do
  @moduledoc """
  Supervisor for L2 Learning Layer components.

  Manages the lifecycle of all neural network and learning components:
  - NeuralEngine: Model building, training, and inference
  - PatternRecognizer: Pattern detection and classification
  - AdaptiveLearner: Online learning and adaptation
  - MemoryNetwork: Working memory and attention
  - ModelRegistry: Model versioning and management
  - TrainingSupervisor: Dynamic training job supervision

  ## Supervision Strategy

  Uses `:rest_for_one` strategy:
  - ModelRegistry must start first (stores all models)
  - NeuralEngine depends on ModelRegistry
  - Other components depend on NeuralEngine

  ## Usage

      # Start as part of application
      {:ok, _pid} = Prismatic3NL.L2Learning.Supervisor.start_link([])

      # Or start manually
      {:ok, _pid} = Supervisor.start_link(
        Prismatic3NL.L2Learning.Supervisor,
        []
      )

  """

  use Supervisor

  require Logger

  @doc """
  Start the L2 Learning supervisor.

  ## Options

  - `:name` - Supervisor name (default: __MODULE__)
  - `:max_models` - Maximum models in registry (default: 100)
  - `:backend` - Tensor backend (:binary, :exla) (default: :binary)
  - `:embedding_dim` - Memory network embedding dimension (default: 256)

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    # Extract configuration
    max_models = Keyword.get(opts, :max_models, 100)
    backend = Keyword.get(opts, :backend, :binary)
    embedding_dim = Keyword.get(opts, :embedding_dim, 256)

    children = [
      # Model Registry - must start first
      {Prismatic3NL.L2Learning.Core.ModelRegistry, [
        max_models: max_models,
        eviction_policy: :lru
      ]},

      # Dynamic supervisor for training jobs
      {DynamicSupervisor, [
        name: Prismatic3NL.L2Learning.TrainingSupervisor,
        strategy: :one_for_one,
        max_children: 10
      ]},

      # Neural Engine
      {Prismatic3NL.L2Learning.NeuralEngine, [
        backend: backend
      ]},

      # Pattern Recognizer
      {Prismatic3NL.L2Learning.PatternRecognizer, [
        cache_size: 1000
      ]},

      # Adaptive Learner
      {Prismatic3NL.L2Learning.AdaptiveLearner, []},

      # Memory Network
      {Prismatic3NL.L2Learning.MemoryNetwork, [
        embedding_dim: embedding_dim,
        max_entries: 1000
      ]},

      # Telemetry handler for L2 Learning
      {Prismatic3NL.L2Learning.Telemetry, []}
    ]

    Logger.info("[L2Learning.Supervisor] Starting L2 Learning Layer...")

    Supervisor.init(children, strategy: :rest_for_one)
  end

  @doc """
  Get supervisor status.
  """
  @spec status() :: map()
  def status do
    children = Supervisor.which_children(__MODULE__)

    %{
      supervisor: __MODULE__,
      children:
        Enum.map(children, fn {id, pid, type, _modules} ->
          %{
            id: id,
            pid: pid,
            type: type,
            alive: is_pid(pid) and Process.alive?(pid)
          }
        end),
      active_count: Enum.count(children, fn {_, pid, _, _} -> is_pid(pid) end)
    }
  end

  @doc """
  Restart a child process.
  """
  @spec restart_child(atom()) :: :ok | {:error, term()}
  def restart_child(child_id) do
    case Supervisor.terminate_child(__MODULE__, child_id) do
      :ok ->
        case Supervisor.restart_child(__MODULE__, child_id) do
          {:ok, _pid} -> :ok
          error -> error
        end

      error ->
        error
    end
  end
end
