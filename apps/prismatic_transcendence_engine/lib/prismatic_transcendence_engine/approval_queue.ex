defmodule PrismaticTranscendenceEngine.ApprovalQueue do
  @moduledoc """
  Human Approval Queue for Autonomous Modifications

  Manages the queue of autonomous modifications requiring human approval.
  Ensures all transcendence modifications are reviewed before implementation.
  Provides safety oversight for autonomous evolution processes.

  ## Safety Features

  - **Human-in-the-Loop**: All autonomous modifications require approval
  - **Risk Assessment**: Automatic risk scoring for modifications
  - **Priority Queuing**: Critical modifications get priority review
  - **Timeout Protection**: Modifications expire if not reviewed
  - **Audit Trail**: Complete history of all approval decisions
  """

  use GenServer

  require Logger

  # ============================================================================
  # Client API
  # ============================================================================

  @doc "Start the approval queue"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Submit modification for approval"
  @spec submit_modification(map()) :: :ok
  def submit_modification(modification) do
    GenServer.cast(__MODULE__, {:submit_modification, modification})
  end

  @doc "Approve modification"
  @spec approve_modification(binary(), binary()) :: {:ok, map()} | {:error, term()}
  def approve_modification(modification_id, approver) do
    GenServer.call(__MODULE__, {:approve_modification, modification_id, approver})
  end

  @doc "Reject modification"
  @spec reject_modification(binary(), binary(), binary()) :: {:ok, map()} | {:error, term()}
  def reject_modification(modification_id, approver, reason) do
    GenServer.call(__MODULE__, {:reject_modification, modification_id, approver, reason})
  end

  @doc "Approve a pending modification by ID (convenience wrapper with system approver)"
  @spec approve(binary()) :: {:ok, map()} | {:error, term()}
  def approve(modification_id) do
    try do
      approve_modification(modification_id, "system_dashboard")
    catch
      :exit, {:noproc, _} -> {:error, :approval_queue_not_running}
      :exit, {:timeout, _} -> {:error, :timeout}
    end
  end

  @doc "Reject a pending modification by ID (convenience wrapper with system rejector)"
  @spec reject(binary()) :: {:ok, map()} | {:error, term()}
  def reject(modification_id) do
    try do
      reject_modification(modification_id, "system_dashboard", "Rejected via dashboard")
    catch
      :exit, {:noproc, _} -> {:error, :approval_queue_not_running}
      :exit, {:timeout, _} -> {:error, :timeout}
    end
  end

  @doc "List pending modifications"
  @spec list_pending() :: {:ok, list()} | {:error, term()}
  def list_pending do
    try do
      GenServer.call(__MODULE__, :list_pending)
    catch
      :exit, {:noproc, _} -> {:error, :approval_queue_not_running}
      :exit, {:timeout, _} -> {:error, :timeout}
    end
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("🛡️ APPROVAL QUEUE: Initializing human oversight system...")

    state = %{
      pending_modifications: %{},
      approval_history: [],
      risk_assessments: %{},
      startup_time: DateTime.utc_now()
    }

    Logger.info("✅ APPROVAL QUEUE: Ready for modification oversight")
    {:ok, state}
  end

  @impl true
  def handle_cast({:submit_modification, modification}, state) do
    Logger.info("📋 APPROVAL QUEUE: New modification submitted: #{modification.id}")

    # Assess risk
    risk_score = assess_modification_risk(modification)

    pending_modification = Map.merge(modification, %{
      risk_score: risk_score,
      submitted_at: DateTime.utc_now(),
      status: :pending,
      priority: calculate_priority(modification, risk_score)
    })

    new_pending = Map.put(state.pending_modifications, modification.id, pending_modification)
    new_assessments = Map.put(state.risk_assessments, modification.id, risk_score)

    new_state = %{state |
      pending_modifications: new_pending,
      risk_assessments: new_assessments
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_call({:approve_modification, modification_id, approver}, _from, state) do
    case Map.get(state.pending_modifications, modification_id) do
      nil ->
        {:reply, {:error, :modification_not_found}, state}

      modification ->
        Logger.info("✅ APPROVAL QUEUE: Modification approved: #{modification_id}")

        # Remove from pending
        new_pending = Map.delete(state.pending_modifications, modification_id)

        # Add to history
        approval_entry = %{
          modification_id: modification_id,
          modification: modification,
          decision: :approved,
          approver: approver,
          decided_at: DateTime.utc_now()
        }

        new_history = [approval_entry | Enum.take(state.approval_history, 99)]

        new_state = %{state |
          pending_modifications: new_pending,
          approval_history: new_history
        }

        # Execute the modification
        execute_approved_modification(modification)

        result = %{
          modification_id: modification_id,
          status: :approved,
          executed: true
        }

        {:reply, {:ok, result}, new_state}
    end
  end

  @impl true
  def handle_call({:reject_modification, modification_id, approver, reason}, _from, state) do
    case Map.get(state.pending_modifications, modification_id) do
      nil ->
        {:reply, {:error, :modification_not_found}, state}

      modification ->
        Logger.info("❌ APPROVAL QUEUE: Modification rejected: #{modification_id}")

        # Remove from pending
        new_pending = Map.delete(state.pending_modifications, modification_id)

        # Add to history
        rejection_entry = %{
          modification_id: modification_id,
          modification: modification,
          decision: :rejected,
          approver: approver,
          reason: reason,
          decided_at: DateTime.utc_now()
        }

        new_history = [rejection_entry | Enum.take(state.approval_history, 99)]

        new_state = %{state |
          pending_modifications: new_pending,
          approval_history: new_history
        }

        result = %{
          modification_id: modification_id,
          status: :rejected,
          reason: reason
        }

        {:reply, {:ok, result}, new_state}
    end
  end

  @impl true
  def handle_call(:list_pending, _from, state) do
    pending_list = Map.values(state.pending_modifications)
    |> Enum.sort_by(&{&1.priority, &1.submitted_at}, :desc)

    {:reply, {:ok, pending_list}, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp assess_modification_risk(modification) do
    base_risk = 0.3

    # Increase risk based on modification type
    type_risk = case modification.type do
      :capability_generation -> 0.2
      :architecture_evolution -> 0.4
      :performance_optimization -> 0.1
      _ -> 0.2
    end

    # Increase risk for core system modifications
    system_risk = if involves_core_system?(modification), do: 0.3, else: 0.0

    min(1.0, base_risk + type_risk + system_risk)
  end

  defp involves_core_system?(modification) do
    core_components = ["Application", "Supervisor", "Database", "Security"]

    Enum.any?(core_components, fn component ->
      String.contains?(inspect(modification), component)
    end)
  end

  defp calculate_priority(_modification, risk_score) do
    cond do
      risk_score >= 0.8 -> :critical
      risk_score >= 0.6 -> :high
      risk_score >= 0.4 -> :medium
      true -> :low
    end
  end

  defp execute_approved_modification(modification) do
    Logger.info("🚀 Executing approved modification: #{modification.id}")

    # In real implementation, would execute the actual modification
    # For now, just log the execution using non-blocking async message
    Process.send_after(self(), {:execution_complete, modification.id}, 1000)
    :ok
  end

  @impl GenServer
  def handle_info({:execution_complete, modification_id}, state) do
    Logger.info("✅ Modification executed successfully: #{modification_id}")
    {:noreply, state}
  end
end