defmodule Prismatic.Chaos.Injectors.ProcessKill do
  @moduledoc """
  Process termination injector for chaos engineering.

  Terminates supervised child processes to test supervision tree resilience,
  automatic restart behavior, and system recovery capabilities. Tracks MTTD
  (Mean Time To Detect) and MTTR (Mean Time To Recover) for resilience scoring.

  ## Chaos Layer

  This injector operates at the **process layer** - testing OTP supervision
  trees, restart strategies, and process lifecycle management.

  ## Safety

  - Only terminates processes under configured supervisors
  - Validates safety checks before every operation
  - Tracks all terminations in ChaosLedger
  - Monitors process recovery automatically
  - Respects entropy budget limits

  ## Termination Signals

  - `:kill` - Immediate termination, cannot be trapped
  - `:brutal_kill` - Supervisor-initiated brutal termination
  - `:shutdown` - Graceful shutdown with timeout
  - `:normal` - Normal exit (simulates clean shutdown)

  ## Metrics Tracked

  - MTTD: Time from termination to detection
  - MTTR: Time from detection to recovery (process restart)
  - Recovery success rate
  - Supervisor restart count

  ## Examples

      # Inject chaos by killing a random supervised process
      {:ok, event} = ProcessKill.inject_chaos(%{
        target_supervisor: Prismatic.Agents.Supervisor,
        signal: :kill
      })

      # Check injector health
      {:ok, health} = ProcessKill.health_check()
  """

  use GenServer

  require Logger

  alias Prismatic.Chaos.{EntropyBudget, Ledger, Metrics, Safety, Types}

  @type injection_state :: %{
          event_id: String.t(),
          target_pid: pid(),
          target_name: String.t(),
          signal: atom(),
          injected_at: DateTime.t(),
          monitor_ref: reference()
        }

  @supported_signals [:kill, :brutal_kill, :shutdown, :normal]

  # Client API

  @doc """
  Starts the ProcessKill injector GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Injects chaos by terminating a supervised process.

  ## Parameters

  - `payload` - Map with configuration:
    - `:target_supervisor` - Supervisor module to target (optional, random if not provided)
    - `:target_process` - Specific process name to target (optional)
    - `:signal` - Termination signal (`:kill`, `:brutal_kill`, `:shutdown`, `:normal`)

  ## Returns

  - `{:ok, event}` - Chaos event created and logged
  - `{:error, reason}` - Safety validation failed or injection error

  ## Examples

      # Kill random supervised process
      {:ok, event} = inject_chaos(%{signal: :kill})

      # Kill specific process
      {:ok, event} = inject_chaos(%{
        target_supervisor: MyApp.Supervisor,
        target_process: "worker_1",
        signal: :brutal_kill
      })
  """
  @spec inject_chaos(map()) :: {:ok, Types.chaos_event()} | {:error, term()}
  def inject_chaos(payload) do
    GenServer.call(__MODULE__, {:inject_chaos, payload}, 30_000)
  end

  @doc """
  Returns health status of the ProcessKill injector.

  ## Returns

      {:ok, %{
        status: :healthy | :degraded,
        active_injections: non_neg_integer(),
        total_injections: non_neg_integer(),
        recovery_rate: float()
      }}
  """
  @spec health_check() :: {:ok, map()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info(
      "[ProcessKill Injector] Initialized",
      chaos: true,
      injector: :process_kill,
      event: :injector_start
    )

    state = %{
      active_injections: %{},
      total_injections: 0,
      successful_recoveries: 0,
      failed_recoveries: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:inject_chaos, payload}, _from, state) do
    # Validate payload
    with {:ok, validated_payload} <- validate_payload(payload),
         # Select target process
         {:ok, target} <- select_target_process(validated_payload),
         # Create chaos event
         event <- create_chaos_event(target, validated_payload),
         # Safety validation
         {:ok, :safe} <- Safety.validate_execution(:process_kill, target.name, payload),
         # Consume entropy budget
         {:ok, _budget} <- EntropyBudget.consume(1) do
      # Execute termination
      case terminate_process(target, validated_payload.signal) do
        :ok ->
          # Monitor process for recovery
          monitor_ref = Process.monitor(target.pid)

          injection_state = %{
            event_id: event.id,
            target_pid: target.pid,
            target_name: target.name,
            signal: validated_payload.signal,
            injected_at: event.inserted_at,
            monitor_ref: monitor_ref
          }

          # Store injection state
          new_state =
            state
            |> put_in([:active_injections, event.id], injection_state)
            |> update_in([:total_injections], &(&1 + 1))

          # Log to Chaos Ledger
          Ledger.log_event(event)

          # Record in Metrics
          Metrics.record_event(event)

          Logger.info(
            "[ProcessKill Injector] Chaos injected",
            chaos: true,
            event_id: event.id,
            target: target.name,
            signal: validated_payload.signal,
            event: :chaos_injected
          )

          {:reply, {:ok, event}, new_state}

        {:error, reason} ->
          Logger.error(
            "[ProcessKill Injector] Injection failed",
            chaos: true,
            target: target.name,
            reason: inspect(reason),
            event: :injection_failed
          )

          {:reply, {:error, reason}, state}
      end
    else
      {:error, reason} = error ->
        Logger.warning(
          "[ProcessKill Injector] Injection blocked",
          chaos: true,
          reason: inspect(reason),
          event: :injection_blocked
        )

        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    total = state.successful_recoveries + state.failed_recoveries

    recovery_rate =
      if total > 0 do
        Float.round(state.successful_recoveries / total, 2)
      else
        1.0
      end

    health = %{
      status: if(recovery_rate >= 0.8, do: :healthy, else: :degraded),
      active_injections: map_size(state.active_injections),
      total_injections: state.total_injections,
      recovery_rate: recovery_rate
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_info({:DOWN, monitor_ref, :process, _pid, reason}, state) do
    # Find injection by monitor_ref
    case find_injection_by_monitor(state.active_injections, monitor_ref) do
      {:ok, event_id, injection} ->
        detected_at = DateTime.utc_now() |> DateTime.truncate(:second)

        # Calculate MTTD (detection latency)
        mttd_ms = DateTime.diff(detected_at, injection.injected_at, :millisecond)

        Logger.info(
          "[ProcessKill Injector] Process termination detected",
          chaos: true,
          event_id: event_id,
          target: injection.target_name,
          reason: inspect(reason),
          mttd_ms: mttd_ms,
          event: :process_detected_down
        )

        # Schedule recovery check
        Process.send_after(self(), {:check_recovery, event_id, detected_at}, 5000)

        # Update state - keep tracking for recovery
        new_state =
          put_in(
            state,
            [:active_injections, event_id, :detected_at],
            detected_at
          )

        {:noreply, new_state}

      :not_found ->
        # Unrelated process death
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:check_recovery, event_id, detected_at}, state) do
    case Map.get(state.active_injections, event_id) do
      nil ->
        # Already cleaned up
        {:noreply, state}

      injection ->
        # Check if process has restarted
        case Process.whereis(String.to_existing_atom(injection.target_name)) do
          nil ->
            # Process not recovered yet, check again later
            Process.send_after(self(), {:check_recovery, event_id, detected_at}, 2000)
            {:noreply, state}

          new_pid when is_pid(new_pid) ->
            # Process recovered!
            resolved_at = DateTime.utc_now() |> DateTime.truncate(:second)
            mttr_ms = DateTime.diff(resolved_at, detected_at, :millisecond)
            total_recovery_ms = DateTime.diff(resolved_at, injection.injected_at, :millisecond)

            # Calculate resilience score
            resilience_score =
              calculate_resilience_score(
                mttd_ms: DateTime.diff(detected_at, injection.injected_at, :millisecond),
                mttr_ms: mttr_ms
              )

            Logger.info(
              "[ProcessKill Injector] Process recovered",
              chaos: true,
              event_id: event_id,
              target: injection.target_name,
              mttr_ms: mttr_ms,
              total_recovery_ms: total_recovery_ms,
              resilience_score: resilience_score,
              event: :process_recovered
            )

            # Update chaos event with recovery data
            updated_event = %{
              id: event_id,
              type: :process_kill,
              target: injection.target_name,
              payload: %{signal: injection.signal},
              inserted_at: injection.injected_at,
              detected_at: detected_at,
              resolved_at: resolved_at,
              outcome: :success,
              resilience_score: resilience_score,
              metadata: %{
                chaos: true,
                mttd_ms: DateTime.diff(detected_at, injection.injected_at, :millisecond),
                mttr_ms: mttr_ms,
                impact_scope: :isolated
              }
            }

            # Log to Ledger
            Ledger.log_event(updated_event)

            # Record in Metrics
            Metrics.record_event(updated_event)

            # Clean up injection state
            new_state =
              state
              |> update_in([:active_injections], &Map.delete(&1, event_id))
              |> update_in([:successful_recoveries], &(&1 + 1))

            {:noreply, new_state}
        end
    end
  end

  # Private Functions

  @spec validate_payload(map()) :: {:ok, map()} | {:error, term()}
  defp validate_payload(payload) do
    signal = Map.get(payload, :signal, :kill)

    cond do
      signal not in @supported_signals ->
        {:error, {:invalid_signal, signal}}

      true ->
        {:ok,
         %{
           target_supervisor: Map.get(payload, :target_supervisor),
           target_process: Map.get(payload, :target_process),
           signal: signal
         }}
    end
  end

  @spec select_target_process(map()) ::
          {:ok, %{pid: pid(), name: String.t(), supervisor: module()}} | {:error, term()}
  defp select_target_process(%{target_process: name}) when not is_nil(name) do
    # Specific process requested
    case Process.whereis(String.to_existing_atom(name)) do
      nil ->
        {:error, {:target_not_found, name}}

      pid ->
        {:ok, %{pid: pid, name: name, supervisor: :unknown}}
    end
  rescue
    ArgumentError ->
      {:error, {:invalid_process_name, name}}
  end

  defp select_target_process(%{target_supervisor: supervisor}) when not is_nil(supervisor) do
    # Random process under specific supervisor
    case get_supervised_children(supervisor) do
      [] ->
        {:error, {:no_children, supervisor}}

      children ->
        child = Enum.random(children)
        {:ok, %{pid: child.pid, name: child.id, supervisor: supervisor}}
    end
  end

  defp select_target_process(_) do
    # Random process from any supervisor
    # Look for common supervisor modules
    supervisors = [
      Prismatic.Agents.Supervisor,
      Prismatic.LLM.Supervisor,
      Prismatic.Crawler.Supervisor
    ]

    supervisors
    |> Enum.map(&get_supervised_children/1)
    |> Enum.reject(&(&1 == []))
    |> case do
      [] ->
        {:error, :no_targets_available}

      children_lists ->
        all_children = List.flatten(children_lists)
        child = Enum.random(all_children)
        {:ok, %{pid: child.pid, name: child.id, supervisor: :random}}
    end
  end

  @spec get_supervised_children(module()) :: [Supervisor.child()]
  defp get_supervised_children(supervisor) do
    case Process.whereis(supervisor) do
      nil ->
        []

      pid ->
        try do
          Supervisor.which_children(pid)
          |> Enum.filter(fn {_id, pid, _type, _modules} -> is_pid(pid) end)
          |> Enum.map(fn {id, pid, type, modules} ->
            %{id: to_string(id), pid: pid, type: type, modules: modules}
          end)
        catch
          :exit, _ -> []
        end
    end
  end

  @spec create_chaos_event(map(), map()) :: Types.chaos_event()
  defp create_chaos_event(target, payload) do
    Types.new_event(:process_kill, target.name, %{
      signal: payload.signal,
      supervisor: target.supervisor
    })
  end

  @spec terminate_process(map(), atom()) :: :ok | {:error, term()}
  defp terminate_process(target, signal) do
    case signal do
      :kill ->
        Process.exit(target.pid, :kill)
        :ok

      :brutal_kill ->
        Process.exit(target.pid, :kill)
        :ok

      :shutdown ->
        Process.exit(target.pid, :shutdown)
        :ok

      :normal ->
        Process.exit(target.pid, :normal)
        :ok
    end
  rescue
    e ->
      {:error, {:termination_failed, Exception.message(e)}}
  end

  @spec find_injection_by_monitor(map(), reference()) ::
          {:ok, String.t(), injection_state()} | :not_found
  defp find_injection_by_monitor(active_injections, monitor_ref) do
    Enum.find_value(active_injections, :not_found, fn {event_id, injection} ->
      if injection.monitor_ref == monitor_ref do
        {:ok, event_id, injection}
      end
    end)
  end

  @spec calculate_resilience_score(keyword()) :: float()
  defp calculate_resilience_score(opts) do
    mttd_ms = Keyword.get(opts, :mttd_ms)
    mttr_ms = Keyword.get(opts, :mttr_ms)

    # Detection score (40% weight)
    detection_score =
      cond do
        mttd_ms <= 100 -> 1.0
        mttd_ms <= 500 -> 0.9
        mttd_ms <= 1000 -> 0.8
        mttd_ms <= 5000 -> 0.6
        true -> 0.4
      end

    # Recovery score (40% weight)
    recovery_score =
      cond do
        mttr_ms <= 1000 -> 1.0
        mttr_ms <= 3000 -> 0.9
        mttr_ms <= 5000 -> 0.8
        mttr_ms <= 10_000 -> 0.6
        true -> 0.4
      end

    # Impact score (20% weight) - process kill is isolated
    impact_score = 1.0

    # Weighted average
    score = 0.4 * detection_score + 0.4 * recovery_score + 0.2 * impact_score
    Float.round(score, 2)
  end
end
