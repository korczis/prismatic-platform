defmodule PrismaticTranscendenceEngine.ApprovalQueue do
  @moduledoc """
  Human approval queue for autonomous system modifications.
  Manages pending approvals, approval/rejection flow, and audit trail.
  """

  use GenServer

  require Logger

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec list_pending() :: {:ok, list()} | {:error, term()}
  def list_pending do
    GenServer.call(__MODULE__, :list_pending, 5_000)
  end

  @spec approve(String.t()) :: {:ok, map()} | {:error, term()}
  def approve(approval_id) do
    GenServer.call(__MODULE__, {:approve, approval_id}, 5_000)
  end

  @spec reject(String.t()) :: {:ok, map()} | {:error, term()}
  def reject(approval_id) do
    GenServer.call(__MODULE__, {:reject, approval_id}, 5_000)
  end

  @spec submit(map()) :: {:ok, map()} | {:error, term()}
  def submit(modification) do
    GenServer.call(__MODULE__, {:submit, modification}, 5_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    state = %{
      pending: [],
      approved: [],
      rejected: [],
      next_id: 1
    }

    Logger.debug("[ApprovalQueue] Started")
    {:ok, state}
  end

  @impl true
  def handle_call(:list_pending, _from, state) do
    {:reply, {:ok, state.pending}, state}
  end

  def handle_call({:approve, id}, _from, state) do
    case Enum.find(state.pending, &(&1.id == id)) do
      nil ->
        {:reply, {:error, "Approval #{id} not found"}, state}

      approval ->
        approved = %{
          approval
          | status: :approved,
            decided_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_pending = Enum.reject(state.pending, &(&1.id == id))
        new_state = %{state | pending: new_pending, approved: [approved | state.approved]}

        Logger.info("[ApprovalQueue] Approved: #{approval.description}")
        {:reply, {:ok, approved}, new_state}
    end
  end

  def handle_call({:reject, id}, _from, state) do
    case Enum.find(state.pending, &(&1.id == id)) do
      nil ->
        {:reply, {:error, "Approval #{id} not found"}, state}

      approval ->
        rejected = %{
          approval
          | status: :rejected,
            decided_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_pending = Enum.reject(state.pending, &(&1.id == id))
        new_state = %{state | pending: new_pending, rejected: [rejected | state.rejected]}

        Logger.info("[ApprovalQueue] Rejected: #{approval.description}")
        {:reply, {:ok, rejected}, new_state}
    end
  end

  def handle_call({:submit, modification}, _from, state) do
    id = "approval-#{state.next_id}"

    approval = %{
      id: id,
      description: Map.get(modification, :description, "System modification"),
      type: Map.get(modification, :type, :code_change),
      risk_level: Map.get(modification, :risk_level, :medium),
      status: :pending,
      submitted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      decided_at: nil
    }

    new_state = %{state | pending: state.pending ++ [approval], next_id: state.next_id + 1}

    {:reply, {:ok, approval}, new_state}
  end
end
