# TACH:EXEMPT - 6 tests in approval_gate_test.exs including async await tests
defmodule PrismaticBrowserOrchestrator.ApprovalGate do
  @moduledoc """
  GenServer managing pending human approval requests for browser actions.

  When the policy guard flags an action as `:require_approval`, the task runtime
  creates an approval request and blocks until an operator approves or denies it
  through the LiveView UI.

  Broadcasts approval events on PubSub for real-time LiveView updates.
  """

  use GenServer

  alias PrismaticBrowser.Types.Action
  alias PrismaticBrowserOrchestrator.Types.{ApprovalRequest, PolicyDecision}

  require Logger

  @pubsub_topic "browser:approvals"
  @default_timeout_ms 300_000

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Request approval for a browser action.

  Creates a pending approval request and broadcasts it via PubSub.
  Returns the approval request ID.
  """
  @spec request_approval(String.t(), Action.t(), PolicyDecision.t()) :: {:ok, String.t()}
  def request_approval(task_id, %Action{} = action, %PolicyDecision{} = decision) do
    GenServer.call(__MODULE__, {:request, task_id, action, decision}, 15_000)
  end

  @doc """
  Wait for an approval decision. Blocks the caller until approved, denied, or timeout.

  Returns `{:ok, :approved}` or `{:ok, :denied, reason}` or `{:error, :timeout}`.
  """
  @spec await(String.t(), non_neg_integer()) ::
          {:ok, :approved} | {:ok, :denied, String.t()} | {:error, :timeout}
  def await(approval_id, timeout_ms \\ @default_timeout_ms) do
    GenServer.call(__MODULE__, {:await, approval_id}, timeout_ms + 1_000)
  end

  @doc """
  Approve a pending request.
  """
  @spec approve(String.t(), String.t()) :: :ok | {:error, :not_found}
  def approve(approval_id, approved_by) when is_binary(approval_id) and is_binary(approved_by) do
    GenServer.call(__MODULE__, {:resolve, approval_id, :approved, approved_by, nil}, 15_000)
  end

  @doc """
  Deny a pending request.
  """
  @spec deny(String.t(), String.t(), String.t()) :: :ok | {:error, :not_found}
  def deny(approval_id, denied_by, reason) when is_binary(approval_id) and is_binary(denied_by) and is_binary(reason) do
    GenServer.call(__MODULE__, {:resolve, approval_id, :denied, denied_by, reason}, 15_000)
  end

  @doc """
  List all pending approval requests.
  """
  @spec list_pending() :: [ApprovalRequest.t()]
  def list_pending do
    GenServer.call(__MODULE__, :list_pending, 15_000)
  end

  # Server implementation

  @impl true
  def init(_opts) do
    {:ok, %{requests: %{}, waiters: %{}}}
  end

  @impl true
  def handle_call({:request, task_id, action, decision}, _from, state) do
    request = ApprovalRequest.new(task_id, action, decision)

    Logger.info("Approval requested: #{request.id} for task #{task_id} (#{action.type})")

    :telemetry.execute(
      [:prismatic_browser, :approval, :requested],
      %{},
      %{approval_id: request.id, task_id: task_id, action_type: action.type}
    )

    broadcast({:approval_requested, request})

    new_state = put_in(state, [:requests, request.id], request)
    {:reply, {:ok, request.id}, new_state}
  end

  @impl true
  def handle_call({:await, approval_id}, from, state) do
    case Map.get(state.requests, approval_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %ApprovalRequest{status: :approved} ->
        {:reply, {:ok, :approved}, state}

      %ApprovalRequest{status: :denied, resolution_reason: reason} ->
        {:reply, {:ok, :denied, reason || "denied"}, state}

      %ApprovalRequest{status: :pending} ->
        new_state = put_in(state, [:waiters, approval_id], from)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_call({:resolve, approval_id, resolution, resolved_by, reason}, _from, state) do
    case Map.get(state.requests, approval_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %ApprovalRequest{status: :pending} = request ->
        updated =
          case resolution do
            :approved -> ApprovalRequest.approve(request, resolved_by)
            :denied -> ApprovalRequest.deny(request, resolved_by, reason || "denied")
          end

        Logger.info("Approval #{resolution}: #{approval_id} by #{resolved_by}")

        :telemetry.execute(
          [:prismatic_browser, :approval, :resolved],
          %{},
          %{approval_id: approval_id, resolution: resolution, resolved_by: resolved_by}
        )

        broadcast({:approval_resolved, updated})

        new_state = put_in(state, [:requests, approval_id], updated)

        new_state =
          case Map.pop(new_state.waiters, approval_id) do
            {nil, _} ->
              new_state

            {waiter, remaining_waiters} ->
              reply =
                case resolution do
                  :approved -> {:ok, :approved}
                  :denied -> {:ok, :denied, reason || "denied"}
                end

              GenServer.reply(waiter, reply)
              %{new_state | waiters: remaining_waiters}
          end

        {:reply, :ok, new_state}

      %ApprovalRequest{} ->
        {:reply, {:error, :already_resolved}, state}
    end
  end

  @impl true
  def handle_call(:list_pending, _from, state) do
    pending =
      state.requests
      |> Map.values()
      |> Enum.filter(&(&1.status == :pending))
      |> Enum.sort_by(& &1.requested_at, {:asc, DateTime})

    {:reply, pending, state}
  end

  defp broadcast(message) do
    Phoenix.PubSub.broadcast(PrismaticCore.PubSub, @pubsub_topic, message)
  rescue
    _ -> :ok
  end
end
