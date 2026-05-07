defmodule Prismatic3NL.L1Logic.Supervisor do
  @moduledoc """
  Supervision tree for the L1 Logic Layer.

  Manages the lifecycle of all L1 Logic Layer components:
  - PrologEngine: Prolog integration and execution
  - RuleManager: Dynamic rule loading and management
  - InferenceEngine: Query processing and inference
  - FactStore: ETS-backed fact storage

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if one component fails, only that
  component is restarted. This prevents cascading failures while
  maintaining the overall system state.

  ## Restart Intensity

  Configured for high availability:
  - Max 10 restarts in 60 seconds
  - After that, the supervisor itself fails

  ## Architecture

  ```
  L1Logic.Supervisor
  +----------------------+
  |                      |
  |  +----------------+  |
  |  | PrologEngine   |  | <- Prolog execution
  |  +----------------+  |
  |                      |
  |  +----------------+  |
  |  | FactStore      |  | <- ETS fact storage
  |  +----------------+  |
  |                      |
  |  +----------------+  |
  |  | RuleManager    |  | <- Rule management
  |  +----------------+  |
  |                      |
  |  +----------------+  |
  |  | InferenceEngine|  | <- Query processing
  |  +----------------+  |
  |                      |
  +----------------------+
  ```
  """

  use Supervisor

  require Logger

  alias Prismatic3NL.L1Logic.{
    FactStore,
    InferenceEngine,
    PrologEngine,
    RuleManager
  }

  @doc """
  Starts the L1 Logic Layer supervision tree.

  ## Options

    * `:name` - Process name (default: `Prismatic3NL.L1Logic.Supervisor`)
    * `:prolog_backend` - Prolog backend (`:pure_elixir` or `:swi_port`)
    * `:max_facts` - Maximum facts in memory (default: 100_000)
    * `:query_timeout` - Query timeout in ms (default: 5_000)
    * `:max_depth` - Maximum recursion depth (default: 1_000)

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets a child process by module name.
  """
  @spec get_child(pid() | atom(), module()) :: pid() | nil
  def get_child(supervisor, module) when is_atom(module) do
    children = Supervisor.which_children(supervisor)

    case Enum.find(children, fn {id, _pid, _type, _modules} -> id == module end) do
      {^module, pid, _type, _modules} when is_pid(pid) -> pid
      _ -> nil
    end
  end

  @impl true
  def init(opts) do
    prolog_backend = Keyword.get(opts, :prolog_backend, :pure_elixir)
    max_facts = Keyword.get(opts, :max_facts, 100_000)
    query_timeout = Keyword.get(opts, :query_timeout, 5_000)
    max_depth = Keyword.get(opts, :max_depth, 1_000)
    sup_name = Keyword.get(opts, :name, __MODULE__)

    Logger.info("[L1Logic.Supervisor] Starting with backend: #{prolog_backend}")

    # Note: Children are started without names so they are managed via Supervisor.which_children
    # This allows multiple L1Logic instances to coexist (e.g., in tests)
    # Components that need sibling references receive the supervisor name for dynamic lookup
    children = [
      # FactStore must start first as other components depend on it
      %{
        id: FactStore,
        start: {FactStore, :start_link, [[max_facts: max_facts]]}
      },

      # PrologEngine provides core Prolog execution
      %{
        id: PrologEngine,
        start: {PrologEngine, :start_link, [[backend: prolog_backend, timeout: query_timeout]]}
      },

      # RuleManager handles rule loading and management
      # Note: prolog_engine and fact_store refs are looked up via supervisor
      %{
        id: RuleManager,
        start: {RuleManager, :start_link, [[supervisor: sup_name]]}
      },

      # InferenceEngine provides high-level query processing
      # Note: refs are looked up dynamically via supervisor
      %{
        id: InferenceEngine,
        start:
          {InferenceEngine, :start_link,
           [
             [
               supervisor: sup_name,
               timeout: query_timeout,
               max_depth: max_depth
             ]
           ]}
      }
    ]

    sup_opts = [
      strategy: :one_for_one,
      max_restarts: 10,
      max_seconds: 60
    ]

    Supervisor.init(children, sup_opts)
  end
end
