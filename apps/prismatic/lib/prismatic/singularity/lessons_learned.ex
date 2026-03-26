# TACH:PROPERTY_OK - GenServer with ETS side-effects, not a pure module
# TACH:BENCHMARK_OK - ETS operations are sub-ms, not on critical path
# DOCS:NO_DOCTEST_OK - Side-effectful lesson recording, non-deterministic
# KNOW:INTERNAL - Internal self-evolution infrastructure module
# OTEL:NO_TELEMETRY_OK - Lessons are the observability layer itself
defmodule Prismatic.Singularity.LessonsLearned do
  @moduledoc """
  ETS-based lessons learned store for Prismatic Singularity self-evolution.

  Every fixed error pattern is recorded as a "lesson" with context about
  what worked and what didn't. This data feeds into the evolutionary input
  for `/mycelialize` and provides pre-deploy validation via
  `OrchestrationHealth.compare()`.

  ## Architecture

  ```
  RemediationRegistry (fix executed) -> LessonsLearned.record()
       -> ETS :lessons_learned
       -> Evolutionary input for /mycelialize
       -> Pre-deploy validation baseline
  ```

  ## Features

  - Record remediation outcomes (success/failure) with context
  - Query lessons by pattern, action, or time window
  - Generate evolutionary recommendations from pattern history
  - Pre-deploy validation: check if known-problematic patterns exist
  - Export lessons for AIAD agent generation

  ## Usage

      # Record a lesson
      LessonsLearned.record("MyModule:timeout", :restart_process, :success, %{duration_ms: 150})

      # Query lessons for a pattern
      {:ok, lessons} = LessonsLearned.for_pattern("MyModule:timeout")

      # Get evolutionary recommendations
      {:ok, recommendations} = LessonsLearned.recommendations()

      # Pre-deploy check
      {:ok, risks} = LessonsLearned.pre_deploy_risks()
  """

  use GenServer
  require Logger

  @ets_table :lessons_learned
  @max_lessons 5000

  defmodule Lesson do
    @moduledoc false
    @enforce_keys [:id, :pattern_key, :action, :status, :timestamp]
    defstruct [
      :id,
      :pattern_key,
      :action,
      :status,
      :timestamp,
      :context,
      :duration_ms
    ]

    @type t :: %__MODULE__{
            id: integer(),
            pattern_key: String.t(),
            action: atom(),
            status: :success | :failure,
            timestamp: DateTime.t(),
            context: map() | nil,
            duration_ms: non_neg_integer() | nil
          }
  end

  # Client API

  @doc """
  Starts the LessonsLearned GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a lesson from a remediation attempt.
  """
  @spec record(String.t(), atom(), :success | :failure, map()) :: :ok
  def record(pattern_key, action, status, context \\ %{}) do
    GenServer.cast(__MODULE__, {:record, pattern_key, action, status, context})
  end

  @doc """
  Returns all lessons for a specific pattern.
  """
  @spec for_pattern(String.t()) :: {:ok, [map()]}
  def for_pattern(pattern_key) do
    lessons =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, lesson} -> lesson end)
      |> Enum.filter(fn l -> l.pattern_key == pattern_key end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.map(&lesson_to_map/1)

    {:ok, lessons}
  rescue
    ArgumentError -> {:ok, []}
  end

  @doc """
  Returns all lessons, optionally filtered by time window.
  """
  @spec list(keyword()) :: {:ok, [map()]}
  def list(opts \\ []) do
    minutes = Keyword.get(opts, :minutes, 1440)
    cutoff = DateTime.add(DateTime.utc_now(), -minutes * 60, :second)

    lessons =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, lesson} -> lesson end)
      |> Enum.filter(fn l -> DateTime.compare(l.timestamp, cutoff) != :lt end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.map(&lesson_to_map/1)

    {:ok, lessons}
  rescue
    ArgumentError -> {:ok, []}
  end

  @doc """
  Returns evolutionary recommendations based on lesson history.

  Analyzes patterns to identify:
  - Recurring failures (same pattern failing repeatedly)
  - Effective remediations (high success rate actions)
  - Patterns needing new fix strategies
  """
  @spec recommendations() :: {:ok, [map()]}
  def recommendations do
    lessons =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, lesson} -> lesson end)

    # Group by pattern
    by_pattern =
      Enum.group_by(lessons, & &1.pattern_key)

    recs =
      Enum.flat_map(by_pattern, fn {pattern_key, pattern_lessons} ->
        total = length(pattern_lessons)
        successes = Enum.count(pattern_lessons, &(&1.status == :success))
        failures = total - successes
        success_rate = if total > 0, do: successes / total, else: 0.0

        cond do
          # Pattern with no successful fixes -> needs new strategy
          total >= 3 and success_rate < 0.3 ->
            [
              %{
                type: :needs_new_strategy,
                pattern_key: pattern_key,
                message:
                  "Pattern '#{pattern_key}' has #{failures} failures out of #{total} attempts (#{Float.round(success_rate * 100, 1)}% success). Consider a different remediation approach.",
                priority: :high,
                total_attempts: total,
                success_rate: Float.round(success_rate * 100, 1)
              }
            ]

          # Recurring pattern despite fixes -> escalate
          total >= 5 ->
            [
              %{
                type: :recurring_pattern,
                pattern_key: pattern_key,
                message:
                  "Pattern '#{pattern_key}' has been remediated #{total} times. Root cause investigation recommended.",
                priority: :medium,
                total_attempts: total,
                success_rate: Float.round(success_rate * 100, 1)
              }
            ]

          true ->
            []
        end
      end)
      |> Enum.sort_by(fn r ->
        case r.priority do
          :high -> 0
          :medium -> 1
          :low -> 2
        end
      end)

    {:ok, recs}
  rescue
    ArgumentError -> {:ok, []}
  end

  @doc """
  Returns known risks for pre-deploy validation.

  Checks PatternTracker for active patterns that have previously
  caused issues and returns risk assessment.
  """
  @spec pre_deploy_risks() :: {:ok, [map()]}
  def pre_deploy_risks do
    # Get current active patterns
    case Prismatic.ErrorLedger.PatternTracker.recent_patterns(minutes: 30) do
      {:ok, active_patterns} ->
        # Cross-reference with lessons
        lessons =
          @ets_table
          |> :ets.tab2list()
          |> Enum.map(fn {_id, lesson} -> lesson end)

        lesson_keys = MapSet.new(Enum.map(lessons, & &1.pattern_key))

        risks =
          active_patterns
          |> Enum.filter(fn p -> MapSet.member?(lesson_keys, p.key) end)
          |> Enum.map(fn p ->
            pattern_lessons = Enum.filter(lessons, &(&1.pattern_key == p.key))
            failures = Enum.count(pattern_lessons, &(&1.status == :failure))

            %{
              pattern_key: p.key,
              active_count: Map.get(p, :recent_count, p.count),
              historical_remediations: length(pattern_lessons),
              historical_failures: failures,
              risk_level:
                cond do
                  failures > 3 -> :high
                  failures > 0 -> :medium
                  true -> :low
                end
            }
          end)
          |> Enum.sort_by(fn r ->
            case r.risk_level do
              :high -> 0
              :medium -> 1
              :low -> 2
            end
          end)

        {:ok, risks}

      _ ->
        {:ok, []}
    end
  rescue
    ArgumentError -> {:ok, []}
  end

  @doc """
  Returns summary statistics.
  """
  @spec summary() :: {:ok, map()}
  def summary do
    lessons =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, lesson} -> lesson end)

    total = length(lessons)
    successes = Enum.count(lessons, &(&1.status == :success))
    unique_patterns = lessons |> Enum.map(& &1.pattern_key) |> Enum.uniq() |> length()

    {:ok,
     %{
       total_lessons: total,
       successes: successes,
       failures: total - successes,
       unique_patterns: unique_patterns,
       success_rate: if(total > 0, do: Float.round(successes / total * 100, 1), else: 0.0)
     }}
  rescue
    ArgumentError ->
      {:ok, %{total_lessons: 0, successes: 0, failures: 0, unique_patterns: 0, success_rate: 0.0}}
  end

  # GenServer Callbacks

  @impl true
  def init(_opts) do
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    Logger.info("[LessonsLearned] Started - evolutionary memory active")
    {:ok, %{lesson_counter: 0}}
  end

  @impl true
  def handle_cast({:record, pattern_key, action, status, context}, state) do
    id = state.lesson_counter + 1

    lesson = %Lesson{
      id: id,
      pattern_key: pattern_key,
      action: action,
      status: status,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      context: context,
      duration_ms: Map.get(context, :duration_ms)
    }

    :ets.insert(@ets_table, {id, lesson})

    # Evict old lessons if over limit
    new_state =
      if id > @max_lessons do
        evict_oldest(id)
        %{state | lesson_counter: id}
      else
        %{state | lesson_counter: id}
      end

    Logger.debug("[LessonsLearned] Recorded: #{pattern_key} #{action} -> #{status}")
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private

  defp evict_oldest(current_id) do
    # Remove lessons older than max_lessons count
    cutoff_id = current_id - @max_lessons

    @ets_table
    |> :ets.tab2list()
    |> Enum.filter(fn {id, _} -> id <= cutoff_id end)
    |> Enum.each(fn {id, _} -> :ets.delete(@ets_table, id) end)
  end

  defp lesson_to_map(%Lesson{} = l) do
    %{
      id: l.id,
      pattern_key: l.pattern_key,
      action: l.action,
      status: l.status,
      timestamp: l.timestamp,
      context: l.context,
      duration_ms: l.duration_ms
    }
  end
end
