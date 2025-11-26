defmodule Prismatic.Orchestrator.TestSupport.Generators do
  @moduledoc """
  StreamData generators for property-based testing.

  Provides reusable generators for:
  - Sessions, Jobs, Artifacts
  - Sequencer test data
  - Supervisor process configurations
  - Event sourcing test data

  Mission: DELTA SQUAD D1 - Property Test Infrastructure
  Date: 2025-11-26
  Status: PRODUCTION-READY
  """

  use ExUnitProperties

  @doc """
  Generate valid session request data
  """
  def session_request_generator do
    gen all(
          type <- member_of(["ir_analysis", "pvm_workflow", "hybrid_execution"]),
          payload <- json_safe_map(),
          user <- string(:alphanumeric, min_length: 1, max_length: 20)
        ) do
      %{
        type: type,
        payload: payload,
        context: %{user: user}
      }
    end
  end

  @doc """
  Generate valid job types
  """
  def job_type_generator do
    member_of([
      :ir_execution,
      :pvm_workflow,
      :hybrid_execution,
      :blackboard_operation,
      :knowledge_saver
    ])
  end

  @doc """
  Generate artifact types
  """
  def artifact_type_generator do
    member_of([
      :agent_result,
      :coordination_message,
      :log_entry,
      :intermediate_data,
      :error_report,
      :metric_snapshot
    ])
  end

  @doc """
  Generate sequence scope identifiers
  """
  def sequence_scope_generator do
    gen all(
          scope_type <- member_of([:global, :session, :job]),
          id <- string(:alphanumeric, min_length: 5, max_length: 30)
        ) do
      case scope_type do
        :global -> :global
        :session -> {:session, id}
        :job -> {:job, id}
      end
    end
  end

  @doc """
  Generate supervisor child configurations
  """
  def supervisor_child_spec_generator do
    gen all(
          module_name <- atom(:alphanumeric),
          restart <- member_of([:permanent, :temporary, :transient]),
          shutdown <- one_of([integer(1..30_000), constant(:infinity)])
        ) do
      %{
        id: module_name,
        start: {module_name, :start_link, [[]]},
        restart: restart,
        shutdown: shutdown,
        type: :worker
      }
    end
  end

  @doc """
  Generate event log entries for replay testing
  """
  def event_generator do
    gen all(
          event_type <-
            member_of([
              :session_created,
              :job_started,
              :job_completed,
              :artifact_collected,
              :error_occurred
            ]),
          timestamp <- datetime_generator(),
          data <- json_safe_map()
        ) do
      %{
        type: event_type,
        timestamp: timestamp,
        data: data
      }
    end
  end

  @doc """
  Generate DateTime values (truncated to seconds for determinism)
  """
  def datetime_generator do
    gen all(
          year <- integer(2020..2030),
          month <- integer(1..12),
          day <- integer(1..28),
          hour <- integer(0..23),
          minute <- integer(0..59),
          second <- integer(0..59)
        ) do
      {:ok, dt} =
        DateTime.new(
          Date.new!(year, month, day),
          Time.new!(hour, minute, second),
          "Etc/UTC"
        )

      dt
    end
  end

  @doc """
  Generate JSON-safe maps
  """
  def json_safe_map(max_depth \\ 3) do
    if max_depth <= 0 do
      map_of(string(:alphanumeric), json_safe_leaf(), max_length: 5)
    else
      one_of([
        map_of(string(:alphanumeric), json_safe_leaf(), max_length: 5),
        map_of(string(:alphanumeric), json_safe_map(max_depth - 1), max_length: 3)
      ])
    end
  end

  @doc """
  Generate JSON-safe leaf values
  """
  def json_safe_leaf do
    one_of([
      string(:alphanumeric),
      integer(),
      float(),
      boolean(),
      constant(nil)
    ])
  end

  @doc """
  Generate lists of unique identifiers
  """
  def unique_id_list_generator(prefix \\ "id") do
    gen all(
          count <- integer(0..10),
          ids <-
            uniq_list_of(string(:alphanumeric, min_length: 5), max_tries: 100, max_length: 10)
        ) do
      Enum.take(ids, count)
      |> Enum.map(fn id -> "#{prefix}-#{id}" end)
    end
  end

  @doc """
  Generate session state machine transitions
  """
  def session_transition_generator do
    member_of([
      {:pending, :running},
      {:running, :completed},
      {:running, :failed},
      {:running, :cancelled}
    ])
  end

  @doc """
  Generate job status transitions
  """
  def job_transition_generator do
    member_of([
      {:pending, :running},
      {:running, :completed},
      {:running, :failed},
      {:running, :timeout},
      {:running, :cancelled}
    ])
  end

  @doc """
  Generate priority levels
  """
  def priority_generator do
    member_of([:low, :normal, :high, :critical])
  end

  @doc """
  Generate timeout values (milliseconds)
  """
  def timeout_generator do
    one_of([
      integer(1000..60_000),
      constant(:infinity)
    ])
  end

  @doc """
  Generate error tuples
  """
  def error_generator do
    gen all(
          reason <- atom(:alphanumeric),
          message <- string(:alphanumeric, min_length: 1, max_length: 100),
          details <- json_safe_map(2)
        ) do
      %{
        reason: reason,
        message: message,
        details: details
      }
    end
  end

  @doc """
  Generate valid ETS table options
  """
  def ets_options_generator do
    gen all(
          table_type <- member_of([:set, :bag, :duplicate_bag, :ordered_set]),
          access <- member_of([:public, :protected, :private]),
          read_concurrency <- boolean(),
          write_concurrency <- boolean()
        ) do
      [
        table_type,
        :named_table,
        access,
        {:read_concurrency, read_concurrency},
        {:write_concurrency, write_concurrency}
      ]
    end
  end

  @doc """
  Generate batch sizes for performance testing
  """
  def batch_size_generator do
    frequency([
      # Small batches
      {5, constant(10)},
      # Medium batches
      {3, constant(100)},
      # Large batches
      {1, constant(1000)},
      # Stress test batches
      {1, constant(10_000)}
    ])
  end

  @doc """
  Generate concurrent operation counts
  """
  def concurrency_level_generator do
    frequency([
      # Low concurrency
      {5, integer(1..10)},
      # Medium concurrency
      {3, integer(10..50)},
      # High concurrency
      {1, integer(50..100)}
    ])
  end

  @doc """
  Generate memory limits (bytes)
  """
  def memory_limit_generator do
    one_of([
      # 1MB
      constant(1 * 1024 * 1024),
      # 10MB
      constant(10 * 1024 * 1024),
      # 100MB
      constant(100 * 1024 * 1024),
      # 1GB
      constant(1024 * 1024 * 1024)
    ])
  end

  @doc """
  Generate latency values (microseconds)
  """
  def latency_generator do
    frequency([
      # Sub-millisecond
      {5, integer(0..1000)},
      # 1-10ms
      {3, integer(1000..10_000)},
      # 10-100ms
      {1, integer(10_000..100_000)}
    ])
  end
end
