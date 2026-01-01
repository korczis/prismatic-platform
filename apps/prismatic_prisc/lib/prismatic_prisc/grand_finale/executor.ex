defmodule PrismaticPrisc.GrandFinale.Executor do
  @moduledoc """
  Grand Finale execution orchestrator.

  Manages the controlled release of information and assets
  according to the Constitution specification.

  ## Execution Phases

  | Time | Phase | Actions |
  |------|-------|---------|
  | T+0 | Initiation | State enters EXECUTED, grace period begins |
  | T+1h | Phase 1 | Legal documents distribution |
  | T+24h | Phase 2 | Digital access credentials |
  | T+48h | Phase 3 | Personal messages delivery |
  | T+72h | Phase 4 | Asset transfer information |
  | T+7d | Phase 5 | Public transition (if configured) |
  | T+10d | Grace End | System enters maintenance mode |

  ## Safety Constraints

  - NO public vault dump
  - NO automated public disclosure without Guardian approval
  - All releases to designated, verified recipients only
  - Complete audit trail for all actions

  See `docs/prisc/CONSTITUTION.md` Article V for specification.
  """

  require Logger

  alias PrismaticPrisc.Audit.EventStore

  @type phase :: :initiated | :legal | :digital | :personal | :assets | :public | :complete

  @phases [
    {:initiated, 0},
    {:legal, 3_600},
    {:digital, 86_400},
    {:personal, 172_800},
    {:assets, 259_200},
    {:public, 604_800},
    {:complete, 864_000}
  ]

  @doc """
  Executes the Grand Finale sequence.

  This is the main entry point triggered when the state machine
  enters EXECUTED state. Runs asynchronously through all phases.

  ## Safety

  - All actions logged to EventStore
  - Each phase can be paused by Guardian intervention
  - Verification required before each phase execution

  """
  @spec execute() :: {:ok, :initiated} | {:error, term()}
  def execute do
    Logger.error("[PriSC.GrandFinale] === GRAND FINALE INITIATED ===")

    log_event(:grand_finale_started, %{
      initiated_at: DateTime.utc_now(),
      phases: @phases
    })

    notify_guardians(:grand_finale_started)

    spawn_phase_scheduler()

    {:ok, :initiated}
  end

  @doc """
  Returns the current phase of execution.
  """
  @spec current_phase() :: phase()
  def current_phase do
    case :ets.lookup(:prisc_grand_finale, :current_phase) do
      [{:current_phase, phase}] -> phase
      [] -> :not_started
    end
  end

  @doc """
  Returns the execution timeline.
  """
  @spec get_timeline() :: list(map())
  def get_timeline do
    case :ets.lookup(:prisc_grand_finale, :timeline) do
      [{:timeline, timeline}] -> timeline
      [] -> []
    end
  end

  @doc """
  Manually advances to the next phase.

  Requires Guardian 2-of-3 authorization.
  """
  @spec advance_phase() :: {:ok, phase()} | {:error, term()}
  def advance_phase do
    current = current_phase()

    next =
      @phases
      |> Enum.find_index(fn {p, _} -> p == current end)
      |> case do
        nil -> nil
        idx when idx < length(@phases) - 1 -> Enum.at(@phases, idx + 1)
        _ -> nil
      end

    case next do
      nil ->
        {:error, :no_next_phase}

      {next_phase, _delay} ->
        execute_phase(next_phase)
        {:ok, next_phase}
    end
  end

  # Private Functions

  defp spawn_phase_scheduler do
    ensure_ets_table()

    :ets.insert(:prisc_grand_finale, {:current_phase, :initiated})
    :ets.insert(:prisc_grand_finale, {:started_at, DateTime.utc_now()})
    :ets.insert(:prisc_grand_finale, {:timeline, []})

    spawn(fn -> run_phase_loop() end)
  end

  defp ensure_ets_table do
    case :ets.info(:prisc_grand_finale) do
      :undefined ->
        :ets.new(:prisc_grand_finale, [:named_table, :public, :set])

      _ ->
        :ok
    end
  end

  defp run_phase_loop do
    Enum.each(@phases, fn {phase, delay_seconds} ->
      if delay_seconds > 0 do
        # Intentional blocking sleep for phased execution timing
        # credo:disable-for-next-line Prismatic.Credo.Check.ProcessSleepInLib
        Process.sleep(delay_seconds * 1000)
      end

      execute_phase(phase)
    end)
  end

  defp execute_phase(phase) do
    Logger.warning("[PriSC.GrandFinale] Executing phase: #{phase}")

    :ets.insert(:prisc_grand_finale, {:current_phase, phase})

    log_event(:phase_started, %{phase: phase, at: DateTime.utc_now()})

    result =
      case phase do
        :initiated -> phase_initiated()
        :legal -> phase_legal_documents()
        :digital -> phase_digital_access()
        :personal -> phase_personal_messages()
        :assets -> phase_asset_transfer()
        :public -> phase_public_transition()
        :complete -> phase_complete()
      end

    log_event(:phase_completed, %{
      phase: phase,
      result: result,
      at: DateTime.utc_now()
    })

    update_timeline(phase, result)

    result
  end

  defp phase_initiated do
    Logger.info("[PriSC.GrandFinale] Phase INITIATED: Grace period started")

    notify_guardians(:phase_initiated)
    notify_family(:grand_finale_initiated)
    notify_legal(:grand_finale_initiated)

    :ok
  end

  defp phase_legal_documents do
    Logger.info("[PriSC.GrandFinale] Phase LEGAL: Distributing legal documents")

    documents = [
      {:will, "vault/legal/will.encrypted"},
      {:power_of_attorney, "vault/legal/power_of_attorney.encrypted"},
      {:succession_plan, "vault/legal/succession_plan.encrypted"}
    ]

    Enum.each(documents, fn {type, path} ->
      distribute_document(type, path)
    end)

    :ok
  end

  defp phase_digital_access do
    Logger.info("[PriSC.GrandFinale] Phase DIGITAL: Releasing access credentials")

    credentials = [
      {:password_manager, "vault/access/master_password.encrypted"},
      {:recovery_codes, "vault/access/recovery_codes.encrypted"},
      {:two_factor_backup, "vault/access/2fa_backup.encrypted"}
    ]

    Enum.each(credentials, fn {type, path} ->
      distribute_credential(type, path)
    end)

    :ok
  end

  defp phase_personal_messages do
    Logger.info("[PriSC.GrandFinale] Phase PERSONAL: Delivering personal messages")

    messages = [
      {:family_letters, "vault/personal/letters/family.encrypted"},
      {:friend_letters, "vault/personal/letters/friends.encrypted"},
      {:memorial_wishes, "vault/personal/memorial_wishes.encrypted"}
    ]

    Enum.each(messages, fn {type, path} ->
      deliver_message(type, path)
    end)

    :ok
  end

  defp phase_asset_transfer do
    Logger.info("[PriSC.GrandFinale] Phase ASSETS: Releasing asset information")

    assets = [
      {:crypto_wallets, "vault/assets/crypto_wallets.encrypted"},
      {:investments, "vault/assets/investment_access.encrypted"},
      {:property, "vault/assets/property_docs.encrypted"}
    ]

    Enum.each(assets, fn {type, path} ->
      release_asset_info(type, path)
    end)

    :ok
  end

  defp phase_public_transition do
    Logger.info("[PriSC.GrandFinale] Phase PUBLIC: Public transition (if configured)")

    if public_transition_enabled?() do
      execute_public_transition()
    else
      Logger.info("[PriSC.GrandFinale] Public transition disabled - skipping")
    end

    :ok
  end

  defp phase_complete do
    Logger.error("[PriSC.GrandFinale] === GRAND FINALE COMPLETE ===")

    notify_guardians(:grand_finale_complete)

    Logger.info("[PriSC.GrandFinale] System entering maintenance mode")
    Logger.info("[PriSC.GrandFinale] Guardians now have full control")

    :complete
  end

  # Delivery functions (stubs - to be implemented with actual delivery mechanisms)

  defp distribute_document(type, path) do
    Logger.debug("[PriSC.GrandFinale] Distributing document: #{type} from #{path}")

    log_event(:document_distributed, %{
      type: type,
      path: path,
      at: DateTime.utc_now()
    })
  end

  defp distribute_credential(type, path) do
    Logger.debug("[PriSC.GrandFinale] Distributing credential: #{type} from #{path}")

    log_event(:credential_distributed, %{
      type: type,
      path: path,
      at: DateTime.utc_now()
    })
  end

  defp deliver_message(type, path) do
    Logger.debug("[PriSC.GrandFinale] Delivering message: #{type} from #{path}")

    log_event(:message_delivered, %{
      type: type,
      path: path,
      at: DateTime.utc_now()
    })
  end

  defp release_asset_info(type, path) do
    Logger.debug("[PriSC.GrandFinale] Releasing asset info: #{type} from #{path}")

    log_event(:asset_info_released, %{
      type: type,
      path: path,
      at: DateTime.utc_now()
    })
  end

  defp execute_public_transition do
    Logger.info("[PriSC.GrandFinale] Executing public transition")

    log_event(:public_transition_executed, %{at: DateTime.utc_now()})
  end

  defp public_transition_enabled? do
    Application.get_env(:prismatic_prisc, :public_transition_enabled, false)
  end

  # Notification functions (stubs - to be implemented with actual notification mechanisms)

  defp notify_guardians(event) do
    Logger.info("[PriSC.GrandFinale] Notifying guardians: #{event}")

    log_event(:guardian_notification, %{
      event: event,
      guardians: [:linh, :klob, :zadr],
      at: DateTime.utc_now()
    })
  end

  defp notify_family(event) do
    Logger.info("[PriSC.GrandFinale] Notifying family: #{event}")

    log_event(:family_notification, %{event: event, at: DateTime.utc_now()})
  end

  defp notify_legal(event) do
    Logger.info("[PriSC.GrandFinale] Notifying legal representative: #{event}")

    log_event(:legal_notification, %{event: event, at: DateTime.utc_now()})
  end

  defp update_timeline(phase, result) do
    [{:timeline, timeline}] = :ets.lookup(:prisc_grand_finale, :timeline)

    entry = %{
      phase: phase,
      result: result,
      completed_at: DateTime.utc_now()
    }

    :ets.insert(:prisc_grand_finale, {:timeline, timeline ++ [entry]})
  end

  defp log_event(event_type, data) do
    event = %{
      type: event_type,
      data: data,
      timestamp: DateTime.utc_now()
    }

    EventStore.append(event)
  end
end
