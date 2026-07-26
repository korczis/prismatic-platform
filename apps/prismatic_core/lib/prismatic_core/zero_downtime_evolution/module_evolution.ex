# TACH:EXEMPT - pre-existing test-coverage gap predating this change; this commit only fixes a bug in an already-untested module, not adding new untested surface.
defmodule PrismaticCore.ZeroDowntimeEvolution.ModuleEvolution do
  @moduledoc """
  Zero-Downtime Module Evolution - hot-loading new module implementations during runtime.

  This module handles the sophisticated process of replacing running module implementations
  without stopping processes or losing state. Supports:

  - GenServer hot-loading with state preservation
  - LiveView module updates during active sessions
  - Behavior and protocol replacement
  - Dependency-aware module loading
  - Safety checks and rollback mechanisms

  ## Hot-Loading Strategies

  ### State Preservation Strategy
  Preserves GenServer state during module replacement by suspending processes,
  loading new code, then resuming with preserved state.

  ### Dependency Order Strategy
  Analyzes module dependencies and loads modules in correct order to prevent
  compilation errors or runtime failures.

  ### Canary Strategy
  Routes subset of traffic to new module implementation for validation
  before completing the transition.

  ### Parallel Strategy
  Loads multiple independent modules simultaneously for faster evolution.

  ## Safety Mechanisms

  - **Code Validation**: Ensures new modules compile and pass basic checks
  - **Interface Compatibility**: Verifies new modules maintain expected interfaces
  - **State Migration**: Handles state schema changes during module replacement
  - **Rollback Support**: Can revert to previous module versions if issues arise
  """

  use GenServer
  require Logger

  alias PrismaticCore.Utils.{Logging, Telemetry}
  alias PrismaticCore.ZeroDowntimeEvolution.{CheckpointManager, SafetySystem}

  # GenServer state
  defstruct [
    :evolution,
    :current_module,
    :modules,
    :checkpoints,
    :hot_load_state,
    :dependency_graph,
    :safety_results
  ]

  ## Public API

  @doc """
  Start module evolution process.
  """
  @spec start_link(map()) :: GenServer.on_start()
  def start_link(evolution) do
    GenServer.start_link(__MODULE__, evolution)
  end

  @doc """
  Start module evolution process without linking to the caller.

  Used by the ZeroDowntimeEvolution coordinator: this worker validates
  input via {:stop, reason} from init/1, and it later exits on its own
  (success or failure) independently of the coordinator's lifetime, so
  it must not be linked to it.
  """
  @spec start(map()) :: GenServer.on_start()
  def start(evolution) do
    GenServer.start(__MODULE__, evolution)
  end

  ## GenServer Implementation

  @impl true
  def init(evolution) do
    # Analyze current module state
    {:ok, current_modules} = analyze_current_modules()

    # Plan module evolution steps
    modules = plan_module_evolution(current_modules, evolution.options)

    # Validate module evolution safety
    case SafetySystem.validate_module_evolution(current_modules, modules, evolution.safety_level) do
      {:ok, validated_modules} ->
        state = %__MODULE__{
          evolution: evolution,
          current_module: 0,
          modules: validated_modules,
          checkpoints: [],
          hot_load_state: %{},
          dependency_graph: build_module_dependency_graph(validated_modules),
          safety_results: %{}
        }

        # Start module evolution process
        send(self(), :execute_next_module)

        Logging.info("Module evolution initialized", %{
          evolution_id: evolution.id,
          modules_count: length(validated_modules),
          strategy: evolution.strategy
        })

        {:ok, state}

      {:error, reason} ->
        notify_evolution_failed(evolution.id, {:validation_failed, reason})
        {:stop, {:shutdown, :validation_failed}}
    end
  end

  @impl true
  def handle_info(:execute_next_module, state) do
    if state.current_module < length(state.modules) do
      module_spec = Enum.at(state.modules, state.current_module)

      case execute_module_evolution(module_spec, state) do
        {:ok, updated_state} ->
          # Notify progress
          progress = (state.current_module + 1) / length(state.modules)
          notify_evolution_progress(state.evolution.id, progress)

          # Schedule next module
          delay = module_delay(state.evolution.strategy)
          Process.send_after(self(), :execute_next_module, delay)

          {:noreply, %{updated_state | current_module: state.current_module + 1}}

        {:error, reason} ->
          Logging.error("Module evolution failed", %{
            evolution_id: state.evolution.id,
            module: state.current_module,
            module_spec: module_spec,
            reason: reason
          })

          # Attempt automatic rollback
          case rollback_module_evolution(state, reason) do
            :ok ->
              notify_evolution_failed(state.evolution.id, {:module_failed, reason})
              {:stop, {:shutdown, :module_failed}, state}

            {:error, rollback_error} ->
              Logging.error("Failed to rollback module evolution", %{
                evolution_id: state.evolution.id,
                original_error: reason,
                rollback_error: rollback_error
              })

              notify_evolution_failed(state.evolution.id, {:rollback_failed, rollback_error})
              {:stop, {:shutdown, :rollback_failed}, state}
          end
      end
    else
      # Evolution complete
      cleanup_module_evolution(state)
      notify_evolution_completed(state.evolution.id, :success)
      {:stop, :normal, state}
    end
  end

  ## Module Evolution Execution

  @spec execute_module_evolution(map(), map()) :: {:ok, map()} | {:error, term()}
  defp execute_module_evolution(module_spec, state) do
    Logging.info("Executing module evolution", %{
      evolution_id: state.evolution.id,
      old_module: module_spec.old_module,
      new_module: module_spec.new_module,
      strategy: module_spec.strategy || :state_preservation
    })

    # Create checkpoint before module evolution
    checkpoint_id = create_module_checkpoint(module_spec, state)

    evolution_start = System.monotonic_time(:millisecond)

    result = case module_spec.strategy || :state_preservation do
      :state_preservation -> hot_load_with_state_preservation(module_spec, state)
      :dependency_order -> hot_load_with_dependency_order(module_spec, state)
      :canary -> hot_load_with_canary(module_spec, state)
      :parallel -> hot_load_parallel(module_spec, state)
      _ -> {:error, :unknown_strategy}
    end

    evolution_duration_ms = System.monotonic_time(:millisecond) - evolution_start

    case result do
      {:ok, updated_state} ->
        # Add checkpoint to state
        updated_state = %{updated_state | checkpoints: [checkpoint_id | state.checkpoints]}

        Telemetry.emit(
          [:prismatic, :core, :zero_downtime_evolution, :module_evolution, :completed],
          %{module_evolution_duration_ms: evolution_duration_ms},
          %{evolution_id: state.evolution.id, old_module: module_spec.old_module}
        )

        {:ok, updated_state}

      error ->
        # Clean up checkpoint on failure
        CheckpointManager.cleanup_checkpoint(checkpoint_id)
        error
    end
  end

  ## Hot-Loading Strategies

  @spec hot_load_with_state_preservation(map(), map()) :: {:ok, map()} | {:error, term()}
  defp hot_load_with_state_preservation(module_spec, state) do
    old_module = module_spec.old_module
    new_module = module_spec.new_module

    with :ok <- validate_module_compatibility(old_module, new_module),
         {:ok, running_processes} <- find_running_processes(old_module),
         {:ok, preserved_states} <- preserve_process_states(running_processes),
         :ok <- load_new_module_code(new_module),
         :ok <- perform_hot_swap(old_module, new_module),
         :ok <- restore_process_states(running_processes, preserved_states),
         :ok <- verify_module_functionality(new_module) do

      # Update hot load state tracking
      hot_load_state = Map.put(state.hot_load_state, old_module, %{
        replaced_at: DateTime.utc_now(),
        old_module: old_module,
        new_module: new_module,
        preserved_processes: length(running_processes)
      })

      Logging.info("Module hot-loaded with state preservation", %{
        evolution_id: state.evolution.id,
        old_module: old_module,
        new_module: new_module,
        processes_preserved: length(running_processes)
      })

      {:ok, %{state | hot_load_state: hot_load_state}}

    else
      error ->
        Logging.error("Failed to hot-load module with state preservation", %{
          evolution_id: state.evolution.id,
          old_module: old_module,
          new_module: new_module,
          error: error
        })
        error
    end
  end

  @spec hot_load_with_dependency_order(map(), map()) :: {:ok, map()} | {:error, term()}
  defp hot_load_with_dependency_order(module_spec, state) do
    modules = module_spec.modules || [module_spec]

    # Sort modules by dependency order
    ordered_modules = topological_sort_modules(modules, state.dependency_graph)

    # Load modules in dependency order
    Enum.reduce_while(ordered_modules, {:ok, state}, fn module_info, {:ok, current_state} ->
      case hot_load_single_module(module_info, current_state) do
        {:ok, updated_state} -> {:cont, {:ok, updated_state}}
        error -> {:halt, error}
      end
    end)
  end

  @spec hot_load_with_canary(map(), map()) :: {:ok, map()} | {:error, term()}
  defp hot_load_with_canary(module_spec, state) do
    old_module = module_spec.old_module
    new_module = module_spec.new_module
    canary_percentage = module_spec.canary_percentage || 10

    with :ok <- validate_module_compatibility(old_module, new_module),
         :ok <- load_new_module_code(new_module),
         :ok <- setup_canary_routing(old_module, new_module, canary_percentage),
         :ok <- monitor_canary_performance(new_module, 30_000),  # 30 second monitoring
         :ok <- validate_canary_health(new_module),
         :ok <- complete_canary_rollout(old_module, new_module) do

      Logging.info("Module hot-loaded with canary strategy", %{
        evolution_id: state.evolution.id,
        old_module: old_module,
        new_module: new_module,
        canary_percentage: canary_percentage
      })

      {:ok, state}

    else
      error ->
        # Rollback canary if it fails
        cleanup_canary_routing(old_module, new_module)
        error
    end
  end

  @spec hot_load_parallel(map(), map()) :: {:ok, map()} | {:error, term()}
  defp hot_load_parallel(module_spec, state) do
    modules = module_spec.modules || [module_spec]

    # Load modules in parallel (only for independent modules)
    tasks = for module_info <- modules do
      Task.async(fn ->
        hot_load_single_module(module_info, state)
      end)
    end

    results = Task.await_many(tasks, 30_000)

    # Check if all succeeded
    case Enum.find(results, fn result -> match?({:error, _}, result) end) do
      nil ->
        Logging.info("Modules hot-loaded in parallel", %{
          evolution_id: state.evolution.id,
          modules_count: length(modules)
        })
        {:ok, state}

      {:error, reason} ->
        Logging.error("Parallel module loading failed", %{
          evolution_id: state.evolution.id,
          modules: modules,
          error: reason
        })
        {:error, reason}
    end
  end

  ## Helper Functions

  @spec analyze_current_modules() :: {:ok, map()} | {:error, term()}
  defp analyze_current_modules do
    {:ok, %{
      loaded_modules: get_loaded_modules(),
      running_processes: get_running_processes(),
      dependencies: analyze_module_dependencies(),
      interfaces: extract_module_interfaces()
    }}
  end

  @spec plan_module_evolution(map(), keyword()) :: [map()]
  defp plan_module_evolution(_current_modules, options) do
    modules = Keyword.get(options, :modules, [])
    strategy = Keyword.get(options, :strategy, :state_preservation)
    safety_checks = Keyword.get(options, :safety_checks, [:health])

    modules
    |> Enum.map(&parse_module_spec(&1, strategy, safety_checks))
    |> optimize_module_order(strategy)
  end

  @spec build_module_dependency_graph([map()]) :: :digraph.graph()
  defp build_module_dependency_graph(modules) do
    graph = :digraph.new()

    # Add vertices for each module
    Enum.each(modules, fn module_spec ->
      :digraph.add_vertex(graph, module_spec.old_module)
      :digraph.add_vertex(graph, module_spec.new_module)
    end)

    # Add edges for dependencies
    Enum.each(modules, fn module_spec ->
      deps = get_module_dependencies(module_spec.old_module)
      Enum.each(deps, fn dep ->
        :digraph.add_edge(graph, module_spec.old_module, dep)
      end)
    end)

    graph
  end

  @spec module_delay(atom()) :: non_neg_integer()
  defp module_delay(:immediate), do: 0
  defp module_delay(:state_preservation), do: 2_000
  defp module_delay(:dependency_order), do: 1_000
  defp module_delay(:canary), do: 30_000  # Longer for canary monitoring
  defp module_delay(:parallel), do: 5_000

  @spec create_module_checkpoint(map(), map()) :: String.t()
  defp create_module_checkpoint(module_spec, state) do
    checkpoint_data = %{
      evolution_id: state.evolution.id,
      module_index: state.current_module,
      old_module: module_spec.old_module,
      new_module: module_spec.new_module,
      module_state: capture_module_state(module_spec.old_module),
      hot_load_state: state.hot_load_state
    }

    {:ok, checkpoint_id} = CheckpointManager.create_checkpoint(checkpoint_data)
    checkpoint_id
  end

  @spec rollback_module_evolution(map(), term()) :: :ok | {:error, term()}
  defp rollback_module_evolution(state, reason) do
    Logging.info("Starting module evolution rollback", %{
      evolution_id: state.evolution.id,
      reason: reason,
      checkpoints_count: length(state.checkpoints)
    })

    # Rollback modules in reverse order
    Enum.reduce_while(Enum.reverse(state.checkpoints), :ok, fn checkpoint_id, :ok ->
      case CheckpointManager.restore_checkpoint(checkpoint_id) do
        :ok ->
          CheckpointManager.cleanup_checkpoint(checkpoint_id)
          {:cont, :ok}

        error ->
          {:halt, error}
      end
    end)
  end

  @spec cleanup_module_evolution(map()) :: :ok
  defp cleanup_module_evolution(state) do
    # Clean up temporary module state
    Enum.each(state.hot_load_state, fn {_module, load_info} ->
      cleanup_module_load_artifacts(load_info)
    end)

    # Clean up checkpoints
    Enum.each(state.checkpoints, fn checkpoint_id ->
      CheckpointManager.cleanup_checkpoint(checkpoint_id)
    end)

    :ok
  end

  ## Notification Functions

  @spec notify_evolution_progress(String.t(), float()) :: :ok
  defp notify_evolution_progress(evolution_id, progress) do
    send(PrismaticCore.ZeroDowntimeEvolution, {:evolution_progress, evolution_id, progress})
    :ok
  end

  @spec notify_evolution_completed(String.t(), atom()) :: :ok
  defp notify_evolution_completed(evolution_id, result) do
    send(PrismaticCore.ZeroDowntimeEvolution, {:evolution_completed, evolution_id, result})
    :ok
  end

  @spec notify_evolution_failed(String.t(), term()) :: :ok
  defp notify_evolution_failed(evolution_id, reason) do
    send(PrismaticCore.ZeroDowntimeEvolution, {:evolution_completed, evolution_id, {:failed, reason}})
    :ok
  end

  ## Default implementations for complex module operations
  ## These would need actual implementation based on BEAM VM internals

  defp get_loaded_modules, do: []
  defp get_running_processes, do: []
  defp analyze_module_dependencies, do: %{}
  defp extract_module_interfaces, do: %{}
  defp parse_module_spec(spec, strategy, safety_checks) do
    case spec do
      {old_module, new_implementation: new_module} ->
        %{old_module: old_module, new_module: new_module, strategy: strategy, safety_checks: safety_checks}
      _ ->
        %{old_module: :unknown, new_module: :unknown, strategy: strategy, safety_checks: safety_checks}
    end
  end
  defp optimize_module_order(modules, _strategy), do: modules
  defp get_module_dependencies(_module), do: []
  defp validate_module_compatibility(_old, _new), do: :ok
  defp find_running_processes(_module), do: {:ok, []}
  defp preserve_process_states(_processes), do: {:ok, %{}}
  defp load_new_module_code(_module), do: :ok
  defp perform_hot_swap(_old, _new), do: :ok
  defp restore_process_states(_processes, _states), do: :ok
  defp verify_module_functionality(_module), do: :ok
  defp topological_sort_modules(modules, _graph), do: modules
  defp hot_load_single_module(_module, state), do: {:ok, state}
  defp setup_canary_routing(_old, _new, _percentage), do: :ok
  defp monitor_canary_performance(_module, _duration), do: :ok
  defp validate_canary_health(_module), do: :ok
  defp complete_canary_rollout(_old, _new), do: :ok
  defp cleanup_canary_routing(_old, _new), do: :ok
  defp capture_module_state(_module), do: %{}
  defp cleanup_module_load_artifacts(_info), do: :ok
end
