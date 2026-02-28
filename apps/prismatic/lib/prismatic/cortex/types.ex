defmodule Prismatic.Cortex.Types do
  @moduledoc """
  Type definitions and structs for the Prismatic Cortex Genesis subsystem.

  This module defines all the core types used throughout the Cortex system,
  including agent metadata, decisions, metrics, and status enums.
  """

  defmodule AgentMeta do
    @moduledoc """
    Metadata structure for cognitive agents in the Cortex system.
    """

    @type status :: :running | :idle | :failed

    @type t :: %__MODULE__{
            id: atom(),
            name: String.t(),
            status: status(),
            uptime: non_neg_integer(),
            last_action: DateTime.t() | nil,
            metadata: map()
          }

    @enforce_keys [:id, :name]
    defstruct [:id, :name, status: :idle, uptime: 0, last_action: nil, metadata: %{}]

    @doc """
    Creates a new AgentMeta struct.

    ## Examples

        iex> Prismatic.Cortex.Types.AgentMeta.new(:quality_gate, "Quality Gatekeeper")
        %Prismatic.Cortex.Types.AgentMeta{
          id: :quality_gate,
          name: "Quality Gatekeeper",
          status: :idle,
          uptime: 0,
          last_action: nil,
          metadata: %{}
        }
    """
    @spec new(atom(), String.t(), Keyword.t()) :: t()
    def new(id, name, opts \\ []) do
      struct!(__MODULE__, Keyword.merge([id: id, name: name], opts))
    end
  end

  defmodule Decision do
    @moduledoc """
    Represents a cognitive decision made by the Cortex Decider.
    """

    @type priority :: :high | :medium | :low
    @type action :: :hygiene_batch | :triage | :refresh | :stable_state
    @type status :: :pending | :executing | :completed | :failed

    @type t :: %__MODULE__{
            id: String.t(),
            timestamp: DateTime.t(),
            trigger: String.t(),
            action: action(),
            priority: priority(),
            status: status(),
            metrics: map(),
            outcome: map() | nil,
            metadata: map()
          }

    @enforce_keys [:id, :timestamp, :trigger, :action, :priority]
    defstruct [
      :id,
      :timestamp,
      :trigger,
      :action,
      :priority,
      status: :pending,
      metrics: %{},
      outcome: nil,
      metadata: %{}
    ]

    @doc """
    Creates a new Decision struct.

    ## Examples

        iex> decision = Prismatic.Cortex.Types.Decision.new(
        ...>   trigger: "quality_score_low",
        ...>   action: :hygiene_batch,
        ...>   priority: :high,
        ...>   metrics: %{score: 85}
        ...> )
        iex> decision.trigger
        "quality_score_low"
        iex> decision.action
        :hygiene_batch
        iex> decision.priority
        :high
        iex> decision.status
        :pending
        iex> decision.metrics
        %{score: 85}
    """
    @spec new(Keyword.t()) :: t()
    def new(opts) do
      id = generate_id()
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

      struct!(
        __MODULE__,
        Keyword.merge(
          [id: id, timestamp: timestamp],
          opts
        )
      )
    end

    defp generate_id do
      "decision_#{System.unique_integer([:positive, :monotonic])}_#{:erlang.phash2(make_ref())}"
    end
  end

  defmodule Metrics do
    @moduledoc """
    Represents a snapshot of system metrics used for cognitive decision-making.
    """

    @type health_status :: :stable | :degrading | :critical

    @type t :: %__MODULE__{
            timestamp: DateTime.t(),
            quality_score: non_neg_integer(),
            todo_backlog: non_neg_integer(),
            violations_rate: float(),
            last_batch_age_hours: float(),
            health_status: health_status(),
            metadata: map()
          }

    @enforce_keys [:timestamp, :quality_score, :todo_backlog]
    defstruct [
      :timestamp,
      :quality_score,
      :todo_backlog,
      violations_rate: 0.0,
      last_batch_age_hours: 0.0,
      health_status: :stable,
      metadata: %{}
    ]

    @doc """
    Creates a new Metrics snapshot.

    ## Examples

        iex> metrics = Prismatic.Cortex.Types.Metrics.new(
        ...>   quality_score: 92,
        ...>   todo_backlog: 350,
        ...>   violations_rate: 0.05
        ...> )
        iex> metrics.quality_score
        92
        iex> metrics.todo_backlog
        350
        iex> metrics.violations_rate
        0.05
        iex> metrics.health_status
        :stable
    """
    @spec new(Keyword.t()) :: t()
    def new(opts) do
      timestamp = Keyword.get(opts, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
      health_status = determine_health_status(opts)

      struct!(
        __MODULE__,
        Keyword.merge(
          [timestamp: timestamp, health_status: health_status],
          opts
        )
      )
    end

    @doc """
    Determines health status based on metrics.

    ## Examples

        iex> Prismatic.Cortex.Types.Metrics.determine_health_status(quality_score: 96, todo_backlog: 100)
        :stable

        iex> Prismatic.Cortex.Types.Metrics.determine_health_status(quality_score: 85, todo_backlog: 450)
        :degrading

        iex> Prismatic.Cortex.Types.Metrics.determine_health_status(quality_score: 75, todo_backlog: 600)
        :critical
    """
    @spec determine_health_status(Keyword.t()) :: health_status()
    def determine_health_status(opts) do
      score = Keyword.get(opts, :quality_score, 100)
      backlog = Keyword.get(opts, :todo_backlog, 0)

      cond do
        score < 80 or backlog > 500 -> :critical
        score < 90 or backlog > 400 -> :degrading
        true -> :stable
      end
    end
  end

  defmodule ExecutionResult do
    @moduledoc """
    Represents the result of executing a cognitive decision.
    """

    @type t :: %__MODULE__{
            decision_id: String.t(),
            start_time: DateTime.t(),
            end_time: DateTime.t() | nil,
            exit_code: non_neg_integer() | nil,
            output: String.t() | nil,
            error: String.t() | nil,
            success: boolean(),
            metadata: map()
          }

    @enforce_keys [:decision_id, :start_time]
    defstruct [
      :decision_id,
      :start_time,
      :end_time,
      :exit_code,
      :output,
      :error,
      success: false,
      metadata: %{}
    ]

    @doc """
    Creates a new ExecutionResult.

    ## Examples

        iex> result = Prismatic.Cortex.Types.ExecutionResult.new("decision_123")
        iex> result.decision_id
        "decision_123"
        iex> result.end_time
        nil
        iex> result.success
        false
    """
    @spec new(String.t(), Keyword.t()) :: t()
    def new(decision_id, opts \\ []) do
      start_time =
        Keyword.get(opts, :start_time, DateTime.utc_now() |> DateTime.truncate(:second))

      struct!(
        __MODULE__,
        Keyword.merge(
          [decision_id: decision_id, start_time: start_time],
          opts
        )
      )
    end

    @doc """
    Updates the result as completed.

    ## Examples

        iex> result = Prismatic.Cortex.Types.ExecutionResult.new("decision_123")
        iex> completed = Prismatic.Cortex.Types.ExecutionResult.complete(result, exit_code: 0, output: "Success")
        iex> completed.exit_code
        0
        iex> completed.output
        "Success"
        iex> completed.success
        true
    """
    @spec complete(t(), Keyword.t()) :: t()
    def complete(%__MODULE__{} = result, opts) do
      end_time = Keyword.get(opts, :end_time, DateTime.utc_now() |> DateTime.truncate(:second))
      exit_code = Keyword.get(opts, :exit_code, 0)
      success = exit_code == 0

      struct!(
        result,
        Keyword.merge(
          [end_time: end_time, exit_code: exit_code, success: success],
          opts
        )
      )
    end
  end

  defmodule UIState do
    @moduledoc """
    Represents the UI state for the Cognitive Scheduler dashboard.
    """

    @type t :: %__MODULE__{
            health_status: Metrics.health_status(),
            quality_score: non_neg_integer(),
            last_update: DateTime.t(),
            agents: list(AgentMeta.t()),
            recent_decisions: list(Decision.t()),
            metrics_history: list(Metrics.t()),
            next_check_seconds: non_neg_integer(),
            metadata: map()
          }

    defstruct health_status: :stable,
              quality_score: 100,
              last_update: nil,
              agents: [],
              recent_decisions: [],
              metrics_history: [],
              next_check_seconds: 30,
              metadata: %{}

    @doc """
    Creates a new UIState.

    ## Examples

        iex> Prismatic.Cortex.Types.UIState.new()
        %Prismatic.Cortex.Types.UIState{
          health_status: :stable,
          quality_score: 100,
          last_update: nil,
          agents: [],
          recent_decisions: [],
          metrics_history: [],
          next_check_seconds: 30,
          metadata: %{}
        }
    """
    @spec new(Keyword.t()) :: t()
    def new(opts \\ []) do
      struct!(__MODULE__, opts)
    end
  end
end
