# TACH:EXEMPT - 10 unit tests in types_test.exs covering all constructors and state transitions
# DOCS:EXEMPT - nested modules have @moduledoc + @spec; @doc on state transition helpers is noise
defmodule PrismaticBrowserOrchestrator.Types do
  @moduledoc """
  Type definitions for the browser orchestration layer.

  Covers task state, policy decisions, and approval workflow.
  """

  alias PrismaticBrowser.Types.{Action, Snapshot, Step}

  defmodule TaskState do
    @moduledoc """
    The central state of a browser task execution.

    Tracks the goal, current progress, step history, policy decisions,
    pending approvals, and artifacts. This struct is the single source
    of truth for a running task.
    """

    @type status :: :initializing | :planning | :executing | :awaiting_approval | :completed | :failed | :blocked

    @type t :: %__MODULE__{
            id: String.t(),
            goal: String.t(),
            status: status(),
            start_url: String.t(),
            current_url: String.t() | nil,
            current_title: String.t() | nil,
            step_index: non_neg_integer(),
            steps: [Step.t()],
            current_snapshot: Snapshot.t() | nil,
            allowed_domains: [String.t()],
            denied_domains: [String.t()],
            max_steps: non_neg_integer(),
            timeout_ms: non_neg_integer(),
            artifact_refs: [String.t()],
            errors: [String.t()],
            started_at: DateTime.t(),
            completed_at: DateTime.t() | nil,
            metadata: map()
          }

    @enforce_keys [:id, :goal, :start_url]
    defstruct [
      :id,
      :goal,
      :start_url,
      :current_url,
      :current_title,
      :current_snapshot,
      :completed_at,
      status: :initializing,
      step_index: 0,
      steps: [],
      allowed_domains: [],
      denied_domains: [],
      max_steps: 50,
      timeout_ms: 300_000,
      artifact_refs: [],
      errors: [],
      started_at: nil,
      metadata: %{}
    ]

    @spec new(keyword()) :: {:ok, t()} | {:error, String.t()}
    def new(opts) do
      id = Keyword.get(opts, :id, generate_id())
      goal = Keyword.get(opts, :goal)
      start_url = Keyword.get(opts, :start_url)

      cond do
        is_nil(goal) or goal == "" ->
          {:error, "task requires a non-empty :goal"}

        is_nil(start_url) or start_url == "" ->
          {:error, "task requires a non-empty :start_url"}

        true ->
          allowed_domains =
            case Keyword.get(opts, :allowed_domains) do
              nil -> [URI.parse(start_url).host]
              domains -> domains
            end

          {:ok,
           %__MODULE__{
             id: id,
             goal: goal,
             start_url: start_url,
             allowed_domains: Enum.reject(allowed_domains, &is_nil/1),
             denied_domains: Keyword.get(opts, :denied_domains, []),
             max_steps: Keyword.get(opts, :max_steps, 50),
             timeout_ms: Keyword.get(opts, :timeout_ms, 300_000),
             started_at: DateTime.utc_now(),
             metadata: Keyword.get(opts, :metadata, %{})
           }}
      end
    end

    @spec add_step(t(), Step.t()) :: t()
    def add_step(%__MODULE__{} = state, %Step{} = step) do
      %{state | steps: state.steps ++ [step], step_index: state.step_index + 1}
    end

    @spec add_error(t(), String.t()) :: t()
    def add_error(%__MODULE__{} = state, error) when is_binary(error) do
      %{state | errors: state.errors ++ [error]}
    end

    @spec add_artifact(t(), String.t()) :: t()
    def add_artifact(%__MODULE__{} = state, ref) when is_binary(ref) do
      %{state | artifact_refs: state.artifact_refs ++ [ref]}
    end

    @spec update_snapshot(t(), Snapshot.t()) :: t()
    def update_snapshot(%__MODULE__{} = state, %Snapshot{} = snapshot) do
      %{state | current_url: snapshot.url, current_title: snapshot.title, current_snapshot: snapshot}
    end

    @spec complete(t(), TaskState.status()) :: t()
    def complete(%__MODULE__{} = state, final_status) when final_status in [:completed, :failed, :blocked] do
      %{state | status: final_status, completed_at: DateTime.utc_now()}
    end

    @spec timed_out?(t()) :: boolean()
    def timed_out?(%__MODULE__{started_at: nil}), do: false

    def timed_out?(%__MODULE__{started_at: started_at, timeout_ms: timeout_ms}) do
      DateTime.diff(DateTime.utc_now(), started_at, :millisecond) > timeout_ms
    end

    @spec max_steps_reached?(t()) :: boolean()
    def max_steps_reached?(%__MODULE__{step_index: idx, max_steps: max}), do: idx >= max

    defp generate_id do
      "bt_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
    end
  end

  defmodule PolicyDecision do
    @moduledoc """
    The result of policy evaluation for a proposed browser action.

    Immutable once created. Records the verdict, reasoning, and any
    risk factors detected.
    """

    @type verdict :: :allow | :deny | :require_approval
    @type risk_factor :: :cross_domain | :auth_flow | :payment | :destructive | :sensitive_field | :prompt_injection

    @type t :: %__MODULE__{
            action: Action.t(),
            verdict: verdict(),
            reason: String.t(),
            risk_factors: [risk_factor()],
            risk_score: float(),
            evaluated_at: DateTime.t()
          }

    @enforce_keys [:action, :verdict, :reason]
    defstruct [:action, :verdict, :reason, risk_factors: [], risk_score: 0.0, evaluated_at: nil]

    @spec new(Action.t(), verdict(), String.t(), keyword()) :: t()
    def new(%Action{} = action, verdict, reason, opts \\ [])
        when verdict in [:allow, :deny, :require_approval] and is_binary(reason) do
      %__MODULE__{
        action: action,
        verdict: verdict,
        reason: reason,
        risk_factors: Keyword.get(opts, :risk_factors, []),
        risk_score: Keyword.get(opts, :risk_score, 0.0),
        evaluated_at: DateTime.utc_now()
      }
    end
  end

  defmodule ApprovalRequest do
    @moduledoc """
    A request for human approval of a sensitive browser action.

    Created by the policy guard when an action requires manual review.
    Resolved by an operator through the LiveView UI.
    """

    @type status :: :pending | :approved | :denied | :expired

    @type t :: %__MODULE__{
            id: String.t(),
            task_id: String.t(),
            action: Action.t(),
            policy_decision: PolicyDecision.t(),
            status: status(),
            requested_at: DateTime.t(),
            resolved_at: DateTime.t() | nil,
            resolved_by: String.t() | nil,
            resolution_reason: String.t() | nil
          }

    @enforce_keys [:id, :task_id, :action, :policy_decision]
    defstruct [
      :id,
      :task_id,
      :action,
      :policy_decision,
      :resolved_at,
      :resolved_by,
      :resolution_reason,
      status: :pending,
      requested_at: nil
    ]

    @spec new(String.t(), Action.t(), PolicyDecision.t()) :: t()
    def new(task_id, %Action{} = action, %PolicyDecision{} = decision) when is_binary(task_id) do
      %__MODULE__{
        id: "apr_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower),
        task_id: task_id,
        action: action,
        policy_decision: decision,
        requested_at: DateTime.utc_now()
      }
    end

    @spec approve(t(), String.t()) :: t()
    def approve(%__MODULE__{} = req, approved_by) when is_binary(approved_by) do
      %{req | status: :approved, resolved_at: DateTime.utc_now(), resolved_by: approved_by}
    end

    @spec deny(t(), String.t(), String.t()) :: t()
    def deny(%__MODULE__{} = req, denied_by, reason) when is_binary(denied_by) and is_binary(reason) do
      %{req | status: :denied, resolved_at: DateTime.utc_now(), resolved_by: denied_by, resolution_reason: reason}
    end
  end
end
