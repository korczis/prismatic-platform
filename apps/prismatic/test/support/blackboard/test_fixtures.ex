defmodule Prismatic.Blackboard.Test.Fixtures do
  @moduledoc """
  Test fixtures for blackboard persistence testing.

  Provides fixture generators for frames, configurations, and adapter configs
  with reasonable defaults and customization options.

  ## Usage

      # Generate basic frame
      frame = frame_fixture()

      # Generate frame with custom data
      frame = frame_fixture(
        frame_id: "custom-123",
        data: %{custom: "data"}
      )

      # Generate persistence configuration
      config = config_fixture(
        adapters: [
          database: %{type: :ecto, priority: :critical}
        ]
      )

      # Generate adapter configuration
      adapter_config = adapter_config_fixture(:database,
        type: :ecto,
        priority: :critical
      )
  """

  @doc """
  Generates a test frame with reasonable defaults.

  ## Options

  - `:frame_id` - Frame ID (default: generated UUID)
  - `:data` - Frame data (default: test payload)
  - `:metadata` - Frame metadata (default: test metadata)
  - `:timestamp` - Frame timestamp (default: current time)
  - `:tags` - Frame tags (default: ["test"])

  ## Examples

      frame = frame_fixture()
      frame = frame_fixture(frame_id: "frame-123")
      frame = frame_fixture(data: %{custom: "data"}, tags: ["integration"])
  """
  def frame_fixture(opts \\ []) do
    frame_id = Keyword.get(opts, :frame_id, "frame-#{:rand.uniform(100_000)}")
    timestamp = Keyword.get(opts, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    %{
      id: frame_id,
      type: Keyword.get(opts, :type, :test_frame),
      data:
        Keyword.get(opts, :data, %{
          test_key: "test_value",
          number: :rand.uniform(1000),
          nested: %{
            inner_key: "inner_value"
          }
        }),
      metadata:
        Keyword.get(opts, :metadata, %{
          source: "test_fixture",
          version: "1.0.0",
          created_by: "test_suite"
        }),
      timestamp: timestamp,
      tags: Keyword.get(opts, :tags, ["test"]),
      posted_at: timestamp,
      posted_by: Keyword.get(opts, :posted_by, :test_agent)
    }
  end

  @doc """
  Generates a batch of test frames.

  ## Options

  - `:count` - Number of frames to generate (default: 10)
  - Additional options passed to `frame_fixture/1`

  ## Examples

      frames = frame_batch_fixture(count: 5)
      frames = frame_batch_fixture(count: 3, tags: ["batch"])
  """
  def frame_batch_fixture(opts \\ []) do
    count = Keyword.get(opts, :count, 10)
    base_opts = Keyword.delete(opts, :count)

    Enum.map(1..count, fn i ->
      frame_fixture(Keyword.merge(base_opts, frame_id: "frame-batch-#{i}"))
    end)
  end

  @doc """
  Generates a persistence configuration with reasonable defaults.

  ## Options

  - `:enabled` - Enable persistence (default: true)
  - `:adapters` - Adapter configurations (default: all adapters)
  - `:async_timeout` - Async operation timeout (default: 30_000ms)
  - `:retry_strategy` - Retry configuration (default: 3 attempts, exponential backoff)

  ## Examples

      config = config_fixture()

      config = config_fixture(
        adapters: [
          database: %{type: :ecto, priority: :critical}
        ]
      )

      config = config_fixture(
        enabled: false,
        async_timeout: 10_000
      )
  """
  def config_fixture(opts \\ []) do
    %{
      enabled: Keyword.get(opts, :enabled, true),
      adapters:
        Keyword.get(opts, :adapters,
          database: %{type: :ecto, priority: :critical, async: true},
          search: %{type: :meilisearch, priority: :high, async: true},
          graph: %{type: :kuzudb, priority: :normal, async: true}
        ),
      async_timeout: Keyword.get(opts, :async_timeout, :timer.seconds(30)),
      retry_strategy:
        Keyword.get(opts, :retry_strategy, %{
          max_attempts: 3,
          backoff: :exponential
        })
    }
  end

  @doc """
  Generates a minimal persistence configuration (disabled).

  ## Examples

      config = minimal_config_fixture()
      # => %{enabled: false, adapters: []}
  """
  def minimal_config_fixture do
    %{
      enabled: false,
      adapters: [],
      async_timeout: :timer.seconds(30),
      retry_strategy: %{max_attempts: 1, backoff: :none}
    }
  end

  @doc """
  Generates an adapter configuration with reasonable defaults.

  ## Parameters

  - `adapter_name` - Adapter name (:database, :search, :graph, :cache)
  - `opts` - Configuration options

  ## Options

  - `:type` - Adapter type (default: inferred from name)
  - `:priority` - Adapter priority (default: :normal)
  - `:async` - Async mode (default: true)
  - `:timeout` - Operation timeout (default: 10_000ms)
  - `:retry_enabled` - Enable retries (default: true)

  ## Examples

      config = adapter_config_fixture(:database)
      # => %{type: :ecto, priority: :critical, async: true, ...}

      config = adapter_config_fixture(:search, priority: :high, async: false)
      # => %{type: :meilisearch, priority: :high, async: false, ...}
  """
  def adapter_config_fixture(adapter_name, opts \\ []) do
    default_type =
      case adapter_name do
        :database -> :ecto
        :search -> :meilisearch
        :graph -> :kuzudb
        :cache -> :ets
        _ -> :mock
      end

    default_priority =
      case adapter_name do
        :database -> :critical
        :search -> :high
        :graph -> :normal
        :cache -> :normal
        _ -> :normal
      end

    %{
      type: Keyword.get(opts, :type, default_type),
      priority: Keyword.get(opts, :priority, default_priority),
      async: Keyword.get(opts, :async, true),
      timeout: Keyword.get(opts, :timeout, :timer.seconds(10)),
      retry_enabled: Keyword.get(opts, :retry_enabled, true),
      max_retries: Keyword.get(opts, :max_retries, 3),
      backoff_ms: Keyword.get(opts, :backoff_ms, 1000)
    }
  end

  @doc """
  Generates a mock adapter configuration for testing.

  ## Options

  - `:name` - Adapter name (default: :test_adapter)
  - `:mode` - Operation mode (default: :success)
  - `:latency_ms` - Simulated latency (default: 0)
  - `:priority` - Adapter priority (default: :normal)

  ## Examples

      config = mock_adapter_config_fixture()

      config = mock_adapter_config_fixture(
        name: :slow_adapter,
        mode: :success,
        latency_ms: 100
      )

      config = mock_adapter_config_fixture(
        name: :failing_adapter,
        mode: :failure
      )
  """
  def mock_adapter_config_fixture(opts \\ []) do
    %{
      name: Keyword.get(opts, :name, :test_adapter),
      type: :mock,
      mode: Keyword.get(opts, :mode, :success),
      latency_ms: Keyword.get(opts, :latency_ms, 0),
      priority: Keyword.get(opts, :priority, :normal),
      async: Keyword.get(opts, :async, true),
      failure_rate: Keyword.get(opts, :failure_rate, 0.3)
    }
  end

  @doc """
  Generates a persistence result structure for testing.

  ## Options

  - `:success` - Success status (default: true)
  - `:adapters` - Adapter results (default: all successful)
  - `:duration_ms` - Operation duration (default: 100ms)
  - `:frame_id` - Frame ID (default: generated)

  ## Examples

      result = persistence_result_fixture()

      result = persistence_result_fixture(
        success: false,
        adapters: [
          database: {:error, :connection_failed}
        ]
      )
  """
  def persistence_result_fixture(opts \\ []) do
    frame_id = Keyword.get(opts, :frame_id, "frame-#{:rand.uniform(100_000)}")
    success = Keyword.get(opts, :success, true)

    default_adapters =
      if success do
        [
          database: {:ok, %{persisted_at: DateTime.utc_now() |> DateTime.truncate(:second)}},
          search: {:ok, %{indexed_at: DateTime.utc_now() |> DateTime.truncate(:second)}},
          graph: {:ok, %{stored_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
        ]
      else
        [
          database: {:error, :connection_failed},
          search: {:error, :timeout},
          graph: {:error, :unavailable}
        ]
      end

    %{
      frame_id: frame_id,
      success: success,
      adapters: Keyword.get(opts, :adapters, default_adapters),
      duration_ms: Keyword.get(opts, :duration_ms, 100),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Generates test data for various frame types.

  ## Frame Types

  - `:agent_message` - Agent communication frame
  - `:task_request` - Task execution frame
  - `:coordination` - Coordination protocol frame
  - `:metric` - Telemetry metric frame
  - `:error` - Error report frame

  ## Examples

      frame = typed_frame_fixture(:agent_message)
      frame = typed_frame_fixture(:task_request, data: %{priority: :high})
  """
  def typed_frame_fixture(type, opts \\ []) do
    base_frame = frame_fixture(Keyword.merge(opts, type: type))

    custom_data =
      case type do
        :agent_message ->
          %{
            sender: "agent-123",
            receiver: "agent-456",
            message_type: :request,
            payload: %{action: "process_data"}
          }

        :task_request ->
          %{
            task_id: "task-#{:rand.uniform(1000)}",
            agent_id: "agent-#{:rand.uniform(100)}",
            priority: :normal,
            params: %{input: "test"}
          }

        :coordination ->
          %{
            coordinator: "orchestrator-1",
            participants: ["agent-1", "agent-2"],
            workflow_id: "workflow-123",
            step: 1
          }

        :metric ->
          %{
            metric_name: "request_duration_ms",
            value: :rand.uniform(1000),
            labels: %{service: "test"},
            unit: "milliseconds"
          }

        :error ->
          %{
            error_type: :exception,
            message: "Test error message",
            stacktrace: ["line 1", "line 2"],
            severity: :error
          }

        _ ->
          %{}
      end

    %{base_frame | data: Map.merge(base_frame.data, custom_data)}
  end
end
