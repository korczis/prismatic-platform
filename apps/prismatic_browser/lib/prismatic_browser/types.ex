# TACH:EXEMPT - 19 unit tests in types_test.exs covering all constructors and edge cases
defmodule PrismaticBrowser.Types do
  @moduledoc """
  Core type definitions for the browser orchestration subsystem.

  All browser actions, snapshots, steps, and execution results are represented
  as strongly typed structs with validation. These types form the contract
  between the planner, policy guard, executor, and artifact store.
  """

  defmodule Target do
    @moduledoc """
    Specifies what element to interact with in the browser.

    Supports CSS selectors, text locators, role/name locators, and test IDs.
    Exactly one locator strategy must be provided.
    """

    @type strategy :: :css | :text | :role | :test_id
    @type t :: %__MODULE__{
            strategy: strategy(),
            value: String.t(),
            role_name: String.t() | nil
          }

    @enforce_keys [:strategy, :value]
    @derive Jason.Encoder
    defstruct [:strategy, :value, :role_name]

    @spec new(map()) :: {:ok, t()} | {:error, String.t()}
    def new(%{strategy: strategy, value: value} = attrs)
        when strategy in [:css, :text, :role, :test_id] and is_binary(value) and value != "" do
      {:ok, %__MODULE__{strategy: strategy, value: value, role_name: Map.get(attrs, :role_name)}}
    end

    def new(_), do: {:error, "target requires :strategy (:css|:text|:role|:test_id) and non-empty :value"}
  end

  defmodule Action do
    @moduledoc """
    A typed browser action proposed by the planner.

    Actions are never freeform text. Each action has a fixed type from a
    closed set, optional target, optional value, and metadata about the
    planner's reasoning.
    """

    @type action_type ::
            :goto
            | :click
            | :type
            | :press
            | :select
            | :scroll
            | :wait_for
            | :extract
            | :screenshot
            | :done
            | :blocked

    @type risk_level :: :low | :medium | :high

    @type t :: %__MODULE__{
            type: action_type(),
            target: PrismaticBrowser.Types.Target.t() | nil,
            value: String.t() | nil,
            reason: String.t(),
            risk: risk_level(),
            confidence: float()
          }

    @enforce_keys [:type, :reason]
    @derive Jason.Encoder
    defstruct [:type, :target, :value, reason: "", risk: :low, confidence: 0.5]

    @valid_types ~w(goto click type press select scroll wait_for extract screenshot done blocked)a

    @spec new(map()) :: {:ok, t()} | {:error, String.t()}
    def new(%{type: type, reason: reason} = attrs) when type in @valid_types and is_binary(reason) do
      target =
        case Map.get(attrs, :target) do
          nil -> nil
          %Target{} = t -> t
          map when is_map(map) -> elem(Target.new(map), 1)
        end

      confidence = Map.get(attrs, :confidence, 0.5)

      if is_float(confidence) and confidence >= 0.0 and confidence <= 1.0 do
        {:ok,
         %__MODULE__{
           type: type,
           target: target,
           value: Map.get(attrs, :value),
           reason: reason,
           risk: Map.get(attrs, :risk, :low),
           confidence: confidence
         }}
      else
        {:error, "confidence must be a float between 0.0 and 1.0"}
      end
    end

    def new(_), do: {:error, "action requires :type (#{inspect(@valid_types)}) and :reason (string)"}

    @spec valid_types() :: [action_type()]
    def valid_types, do: @valid_types

    @spec terminal?(t()) :: boolean()
    def terminal?(%__MODULE__{type: type}) when type in [:done, :blocked], do: true
    def terminal?(_), do: false

    @spec requires_target?(action_type()) :: boolean()
    def requires_target?(type) when type in [:click, :type, :press, :select, :wait_for, :extract], do: true
    def requires_target?(_), do: false
  end

  defmodule Snapshot do
    @moduledoc """
    A point-in-time capture of browser page state.

    Taken before and after each action to enable audit, replay, and debugging.
    Visible text is stored as a hash to limit memory; full text available on demand.
    """

    @type t :: %__MODULE__{
            url: String.t(),
            title: String.t(),
            visible_text_hash: String.t() | nil,
            visible_text_summary: String.t() | nil,
            screenshot_ref: String.t() | nil,
            timestamp: DateTime.t()
          }

    @enforce_keys [:url, :title, :timestamp]
    @derive Jason.Encoder
    defstruct [:url, :title, :visible_text_hash, :visible_text_summary, :screenshot_ref, :timestamp]

    @spec new(map()) :: {:ok, t()} | {:error, String.t()}
    def new(%{url: url, title: title} = attrs) when is_binary(url) and is_binary(title) do
      {:ok,
       %__MODULE__{
         url: url,
         title: title,
         visible_text_hash: Map.get(attrs, :visible_text_hash),
         visible_text_summary: Map.get(attrs, :visible_text_summary),
         screenshot_ref: Map.get(attrs, :screenshot_ref),
         timestamp: Map.get(attrs, :timestamp, DateTime.utc_now())
       }}
    end

    def new(_), do: {:error, "snapshot requires :url and :title as strings"}
  end

  defmodule Step do
    @moduledoc """
    A single step in a browser task execution.

    Records the action taken, pre/post snapshots, timing, and outcome.
    Steps are immutable once completed.
    """

    @type status :: :pending | :running | :completed | :failed | :skipped

    @type t :: %__MODULE__{
            index: non_neg_integer(),
            action: PrismaticBrowser.Types.Action.t(),
            snapshot_before: PrismaticBrowser.Types.Snapshot.t() | nil,
            snapshot_after: PrismaticBrowser.Types.Snapshot.t() | nil,
            started_at: DateTime.t() | nil,
            completed_at: DateTime.t() | nil,
            duration_ms: non_neg_integer() | nil,
            status: status(),
            error: String.t() | nil,
            extracted_data: map() | nil
          }

    @enforce_keys [:index, :action]
    @derive Jason.Encoder
    defstruct [
      :index,
      :action,
      :snapshot_before,
      :snapshot_after,
      :started_at,
      :completed_at,
      :duration_ms,
      :error,
      :extracted_data,
      status: :pending
    ]

    @spec new(non_neg_integer(), PrismaticBrowser.Types.Action.t()) :: t()
    def new(index, %Action{} = action) when is_integer(index) and index >= 0 do
      %__MODULE__{index: index, action: action, status: :pending}
    end

    @spec mark_running(t()) :: t()
    def mark_running(%__MODULE__{} = step) do
      %{step | status: :running, started_at: DateTime.utc_now()}
    end

    @spec mark_completed(t(), Snapshot.t() | nil, map() | nil) :: t()
    def mark_completed(%__MODULE__{started_at: started_at} = step, snapshot_after, extracted_data \\ nil) do
      now = DateTime.utc_now()

      duration_ms =
        if started_at, do: DateTime.diff(now, started_at, :millisecond), else: 0

      %{
        step
        | status: :completed,
          completed_at: now,
          duration_ms: duration_ms,
          snapshot_after: snapshot_after,
          extracted_data: extracted_data
      }
    end

    @spec mark_failed(t(), String.t()) :: t()
    def mark_failed(%__MODULE__{started_at: started_at} = step, error) when is_binary(error) do
      now = DateTime.utc_now()

      duration_ms =
        if started_at, do: DateTime.diff(now, started_at, :millisecond), else: 0

      %{step | status: :failed, completed_at: now, duration_ms: duration_ms, error: error}
    end

    @spec mark_skipped(t(), String.t()) :: t()
    def mark_skipped(%__MODULE__{} = step, reason) when is_binary(reason) do
      %{step | status: :skipped, error: reason}
    end
  end

  defmodule ExecutionResult do
    @moduledoc """
    The final result of a browser task execution.

    Summarizes all steps, artifacts, timing, and overall outcome.
    """

    @type status :: :success | :partial | :failed | :blocked

    @type t :: %__MODULE__{
            task_id: String.t(),
            status: status(),
            steps: [PrismaticBrowser.Types.Step.t()],
            artifact_refs: [String.t()],
            total_duration_ms: non_neg_integer(),
            completed_at: DateTime.t()
          }

    @enforce_keys [:task_id, :status, :steps]
    @derive Jason.Encoder
    defstruct [:task_id, :status, :steps, artifact_refs: [], total_duration_ms: 0, completed_at: nil]

    @spec build(String.t(), [Step.t()], [String.t()]) :: t()
    def build(task_id, steps, artifact_refs \\ []) when is_binary(task_id) and is_list(steps) do
      total_ms = steps |> Enum.map(& &1.duration_ms) |> Enum.reject(&is_nil/1) |> Enum.sum()

      status =
        cond do
          Enum.all?(steps, &(&1.status == :completed)) -> :success
          Enum.any?(steps, &(&1.status == :failed)) -> :failed
          Enum.any?(steps, &(&1.status == :completed)) -> :partial
          true -> :blocked
        end

      %__MODULE__{
        task_id: task_id,
        status: status,
        steps: steps,
        artifact_refs: artifact_refs,
        total_duration_ms: total_ms,
        completed_at: DateTime.utc_now()
      }
    end
  end
end
