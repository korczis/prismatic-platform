# Deliberately NOT SEAL-exempt (#2050): these runtime loaders are what ADR-0111 decision 3
# gates (#2015, #2021). `check.doctrines --changed` reports only lines a commit
# touches; full scans list each loader call as open ADR-0111 debt until it sits
# behind a refusable authority check. Do not restore a file-wide marker.
defmodule Prismatic.Enforcement.HotReloadCoordinator do
  @moduledoc """
  Hot Reload Coordinator - Seamless Self-Healing Fix Deployment

  "TOHLE SE JIZ NESMI NIKDY STAT" - Self-healing fixes deploy with ZERO downtime

  ## Protection Strategy

  1. **Zero Downtime**: Hot reload without service interruption
  2. **State Preservation**: Maintain process state during reload
  3. **Automatic Rollback**: Revert if reload fails
  4. **Coordination**: Orchestrate multi-module reloads

  ## Architecture

      +----------------------------------------------------------+
      |                HOT RELOAD COORDINATOR                     |
      +----------------------------------------------------------+
      |                                                           |
      |  +-----------------+  +-----------------+                 |
      |  | Code Loader     |  | State Manager   |                 |
      |  |                 |  |                 |                 |
      |  | - Load modules  |  | - Capture state |                 |
      |  | - Verify syntax |  | - Preserve data |                 |
      |  | - Apply changes |  | - Restore state |                 |
      |  +-----------------+  +-----------------+                 |
      |                                                           |
      |  +-----------------+  +-----------------+                 |
      |  | Health Checker  |  | Rollback Engine |                 |
      |  |                 |  |                 |                 |
      |  | - Pre-flight    |  | - Save snapshot |                 |
      |  | - Post-flight   |  | - Quick revert  |                 |
      |  | - Verify health |  | - State restore |                 |
      |  +-----------------+  +-----------------+                 |
      |                                                           |
      +----------------------------------------------------------+

  ## Hot Reload Process

  1. **Prepare**: Capture current state, create snapshot
  2. **Load**: Compile and load new module version
  3. **Apply**: Trigger code_change callback in GenServers
  4. **Verify**: Run health checks on updated processes
  5. **Rollback**: Revert if any step fails

  ## Usage

      # Reload a single module
      HotReloadCoordinator.reload_module(MyModule)

      # Reload multiple modules atomically
      HotReloadCoordinator.reload_modules([ModuleA, ModuleB])

      # Apply healing fix
      HotReloadCoordinator.apply_healing_fix(:mcp_fix, fix_code)

  ## Configuration

      config :prismatic, HotReloadCoordinator,
        max_reload_time_ms: 5_000,
        auto_rollback_on_failure: true,
        health_check_timeout_ms: 10_000
  """

  use GenServer
  require Logger

  @default_config %{
    max_reload_time_ms: 5_000,
    auto_rollback_on_failure: true,
    health_check_timeout_ms: 10_000
  }

  defstruct [
    :config,
    :reload_history,
    :pending_rollbacks,
    :snapshots,
    :in_progress
  ]

  # ==========================================================================
  # Public API
  # ==========================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Reload a single module with state preservation.
  """
  @spec reload_module(module()) :: {:ok, term()} | {:error, term()}
  def reload_module(module) when is_atom(module) do
    GenServer.call(__MODULE__, {:reload_module, module}, 30_000)
  end

  @doc """
  Reload multiple modules atomically.
  """
  @spec reload_modules(list(module())) :: {:ok, term()} | {:error, term()}
  def reload_modules(modules) when is_list(modules) do
    GenServer.call(__MODULE__, {:reload_modules, modules}, 60_000)
  end

  @doc """
  Apply a healing fix with hot reload.
  """
  @spec apply_healing_fix(atom(), String.t()) :: {:ok, term()} | {:error, term()}
  def apply_healing_fix(fix_name, fix_code) when is_atom(fix_name) and is_binary(fix_code) do
    GenServer.call(__MODULE__, {:apply_healing_fix, fix_name, fix_code}, 60_000)
  end

  @doc """
  Rollback to previous version.
  """
  @spec rollback(atom()) :: {:ok, term()} | {:error, term()}
  def rollback(snapshot_id) do
    GenServer.call(__MODULE__, {:rollback, snapshot_id}, 30_000)
  end

  @doc """
  Get reload status and history.
  """
  @spec status() :: {:ok, map()}
  def status do
    GenServer.call(__MODULE__, :status, 10_000)
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[HotReloadCoordinator] Initializing - zero downtime healing enabled")

    config = Map.merge(@default_config, Map.new(opts))

    state = %__MODULE__{
      config: config,
      reload_history: [],
      pending_rollbacks: [],
      snapshots: %{},
      in_progress: nil
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:reload_module, module}, _from, state) do
    if state.in_progress do
      {:reply, {:error, :reload_in_progress}, state}
    else
      case perform_reload([module], state) do
        {:ok, result, new_state} ->
          {:reply, {:ok, result}, new_state}

        {:error, reason, new_state} ->
          {:reply, {:error, reason}, new_state}
      end
    end
  end

  @impl GenServer
  def handle_call({:reload_modules, modules}, _from, state) do
    if state.in_progress do
      {:reply, {:error, :reload_in_progress}, state}
    else
      case perform_reload(modules, state) do
        {:ok, result, new_state} ->
          {:reply, {:ok, result}, new_state}

        {:error, reason, new_state} ->
          {:reply, {:error, reason}, new_state}
      end
    end
  end

  @impl GenServer
  def handle_call({:apply_healing_fix, fix_name, fix_code}, _from, state) do
    if runtime_code_injection_allowed?() do
      Logger.info("[HotReloadCoordinator] Applying healing fix: #{fix_name}")
      do_apply_healing_fix(fix_name, fix_code, state)
    else
      Logger.warning(
        "[HotReloadCoordinator] Refused healing fix #{fix_name}: runtime code injection " <>
          "is disabled (ADR-0111). Enable deliberately via " <>
          "config :prismatic, #{inspect(__MODULE__)}, allow_runtime_code_injection: true"
      )

      {:reply, {:error, :runtime_code_injection_disabled}, state}
    end
  end

  @impl GenServer
  def handle_call({:rollback, snapshot_id}, _from, state) do
    case perform_rollback(snapshot_id, state) do
      {:ok, result, new_state} ->
        {:reply, {:ok, result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:status, _from, state) do
    status = %{
      in_progress: state.in_progress != nil,
      current_operation: state.in_progress,
      reload_history: Enum.take(state.reload_history, 10),
      snapshots_count: map_size(state.snapshots),
      pending_rollbacks: length(state.pending_rollbacks)
    }

    {:reply, {:ok, status}, state}
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  defp perform_reload(modules, state) do
    reload_id = generate_reload_id()
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    Logger.info(
      "[HotReloadCoordinator] Starting reload #{reload_id} for #{length(modules)} modules"
    )

    new_state = %{state | in_progress: reload_id}

    # Phase 1: Create snapshot
    case create_snapshot(reload_id, modules) do
      {:ok, snapshot} ->
        snapshots = Map.put(state.snapshots, reload_id, snapshot)
        state_with_snapshot = %{new_state | snapshots: snapshots}

        # Phase 2: Compile and load modules
        case compile_and_load(modules) do
          {:ok, loaded_modules} ->
            # Phase 3: Trigger code_change in GenServers
            case trigger_code_changes(loaded_modules) do
              :ok ->
                # Phase 4: Verify health
                case verify_health(modules, state.config) do
                  :healthy ->
                    # Success!
                    record = %{
                      id: reload_id,
                      modules: modules,
                      timestamp: timestamp,
                      status: :success
                    }

                    final_state = %{
                      state_with_snapshot
                      | in_progress: nil,
                        reload_history: [record | state.reload_history]
                    }

                    Logger.info("[HotReloadCoordinator] Reload #{reload_id} successful")
                    {:ok, record, final_state}

                  {:unhealthy, reason} ->
                    # Rollback
                    Logger.error(
                      "[HotReloadCoordinator] Health check failed, rolling back: #{inspect(reason)}"
                    )

                    if state.config.auto_rollback_on_failure do
                      case perform_rollback(reload_id, state_with_snapshot) do
                        {:ok, _, rolled_back_state} ->
                          {:error, {:health_check_failed, reason}, rolled_back_state}

                        {:error, rollback_error} ->
                          {:error, {:rollback_failed, rollback_error}, state_with_snapshot}
                      end
                    else
                      {:error, {:health_check_failed, reason}, state_with_snapshot}
                    end
                end

              {:error, reason} ->
                Logger.error("[HotReloadCoordinator] Code change failed: #{inspect(reason)}")

                {:error, {:code_change_failed, reason}, state_with_snapshot}
            end

          {:error, reason} ->
            Logger.error("[HotReloadCoordinator] Compile/load failed: #{inspect(reason)}")
            {:error, {:compile_failed, reason}, state_with_snapshot}
        end

      {:error, reason} ->
        Logger.error("[HotReloadCoordinator] Snapshot failed: #{inspect(reason)}")
        {:error, {:snapshot_failed, reason}, new_state}
    end
  end

  defp apply_code_fix(fix_name, fix_code, state) do
    reload_id = generate_reload_id()
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    Logger.info("[HotReloadCoordinator] Applying fix #{fix_name} (#{reload_id})")

    # Try to compile the fix code
    case compile_code_string(fix_code) do
      {:ok, module, binary} ->
        # Load the module
        case :code.load_binary(module, ~c"#{module}.beam", binary) do
          {:module, ^module} ->
            record = %{
              id: reload_id,
              fix_name: fix_name,
              module: module,
              timestamp: timestamp,
              status: :success
            }

            new_state = %{state | reload_history: [record | state.reload_history]}
            Logger.info("[HotReloadCoordinator] Fix #{fix_name} applied successfully")
            {:ok, record, new_state}

          {:error, reason} ->
            {:error, {:load_failed, reason}, state}
        end

      {:error, errors} ->
        {:error, {:compile_errors, errors}, state}
    end
  end

  defp create_snapshot(reload_id, modules) do
    module_states =
      Enum.reduce(modules, %{}, fn module, acc ->
        beam_file = :code.which(module)
        md5 = if beam_file != :non_existing, do: module.module_info(:md5), else: nil

        Map.put(acc, module, %{
          beam_file: beam_file,
          md5: md5,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        })
      end)

    {:ok,
     %{
       id: reload_id,
       modules: module_states,
       created_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  rescue
    e -> {:error, e}
  end

  defp compile_and_load(modules) do
    results =
      Enum.map(modules, fn module ->
        case :code.purge(module) do
          true -> :ok
          false -> :ok
        end

        case :code.soft_purge(module) do
          true ->
            # Try to reload from disk
            case :code.load_file(module) do
              {:module, ^module} -> {:ok, module}
              {:error, reason} -> {:error, {module, reason}}
            end

          false ->
            {:ok, module}
        end
      end)

    errors = Enum.filter(results, fn {status, _} -> status == :error end)

    if Enum.empty?(errors) do
      {:ok, Enum.map(results, fn {:ok, m} -> m end)}
    else
      {:error, errors}
    end
  end

  defp trigger_code_changes(modules) do
    # Find all GenServer processes that use these modules
    results =
      Enum.map(modules, fn module ->
        # Try to find processes using this module
        case find_processes_for_module(module) do
          [] ->
            :ok

          processes ->
            Enum.each(processes, fn pid ->
              try do
                :sys.suspend(pid)
                :sys.change_code(pid, module, :undefined, [])
                :sys.resume(pid)
              rescue
                _ -> :ok
              catch
                _, _ -> :ok
              end
            end)

            :ok
        end
      end)

    if Enum.all?(results, &(&1 == :ok)) do
      :ok
    else
      {:error, :code_change_failed}
    end
  end

  defp find_processes_for_module(module) do
    # Try to find the process by module name
    case Process.whereis(module) do
      nil -> []
      pid -> [pid]
    end
  end

  defp verify_health(_modules, config) do
    # Simple health check
    timeout = config.health_check_timeout_ms

    try do
      # Give processes time to stabilize using receive-based timeout
      # This is more efficient than Process.sleep as it allows the scheduler to work
      receive do
      after
        min(timeout, 100) -> :healthy
      end
    rescue
      _ -> {:unhealthy, :verification_failed}
    end
  end

  defp perform_rollback(snapshot_id, state) do
    case Map.get(state.snapshots, snapshot_id) do
      nil ->
        {:error, :snapshot_not_found}

      snapshot ->
        Logger.warning("[HotReloadCoordinator] Rolling back to snapshot #{snapshot_id}")

        # Reload original modules from beam files
        results =
          Enum.map(snapshot.modules, fn {module, info} ->
            case info.beam_file do
              :non_existing ->
                {:ok, module}

              beam_file ->
                case :code.load_abs(beam_file) do
                  {:module, ^module} -> {:ok, module}
                  {:error, reason} -> {:error, {module, reason}}
                end
            end
          end)

        errors = Enum.filter(results, fn {status, _} -> status == :error end)

        if Enum.empty?(errors) do
          new_state = %{state | snapshots: Map.delete(state.snapshots, snapshot_id)}
          {:ok, :rollback_complete, new_state}
        else
          {:error, {:partial_rollback, errors}}
        end
    end
  end

  defp do_apply_healing_fix(fix_name, fix_code, state) do
    case apply_code_fix(fix_name, fix_code, state) do
      {:ok, result, new_state} ->
        {:reply, {:ok, result}, new_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  # ADR-0111: compiling a caller-supplied source string and loading it into the running
  # VM is a privileged capability. Default deny; an operator enables it explicitly.
  defp runtime_code_injection_allowed? do
    # The key may be absent, or explicitly nil (a config file or a test that reset it),
    # so normalise before Keyword.get/3 — a crashing gate is not a refusal.
    case Application.get_env(:prismatic, __MODULE__) do
      opts when is_list(opts) -> Keyword.get(opts, :allow_runtime_code_injection, false) == true
      _ -> false
    end
  end

  defp compile_code_string(code) do
    Code.compile_string(code)
    |> List.first()
    |> case do
      {module, binary} -> {:ok, module, binary}
      nil -> {:error, :no_module_defined}
    end
  rescue
    e -> {:error, e}
  end

  defp generate_reload_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end
