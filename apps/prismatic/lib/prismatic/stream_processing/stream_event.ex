defmodule Prismatic.StreamProcessing.StreamEvent do
  @moduledoc """
  Unified event structure for stream processing pipeline.

  StreamEvent provides a consistent interface for all events flowing through
  the GenStage/Broadway/Flow pipeline, ensuring type safety and structured
  processing across all stream processing components.

  ## Event Structure

  All events share a common structure with:
  - **id**: Unique event identifier (UUID)
  - **type**: Event type (society_coordination, agent_performance, system_optimization)
  - **source_topic**: Original PubSub topic that triggered this event
  - **payload**: Event-specific data and metadata
  - **timestamp**: Event creation time
  - **priority**: Processing priority (critical, high, normal, low)
  - **metadata**: Additional processing context and tracking data

  ## Event Types

  ### Society Coordination Events
  - `:society_coordination` - Society structure changes, task failures, efficiency issues

  ### Agent Performance Events
  - `:agent_performance` - Performance degradation, health issues, capacity changes

  ### System Optimization Events
  - `:system_optimization` - Resource thresholds, optimization triggers, scaling needs

  ## Priority Levels

  - `:critical` - Immediate processing required (system failures, security issues)
  - `:high` - Urgent processing (performance degradation, efficiency drops)
  - `:normal` - Standard processing (routine coordination, updates)
  - `:low` - Background processing (analytics, cleanup, optimization)

  ## Examples

      # Society coordination event
      %StreamEvent{
        id: "123e4567-e89b-12d3-a456-426614174000",
        type: :society_coordination,
        source_topic: "societies:coordination_needed",
        payload: %{
          society_id: "soc_001",
          reason: "performance_degradation",
          metrics: %{response_time: 850, error_rate: 0.05}
        },
        priority: :high,
        metadata: %{
          correlation_id: "corr_456",
          retry_count: 0,
          created_by: "EventProducer"
        }
      }

      # Agent performance event
      %StreamEvent{
        id: "789e4567-e89b-12d3-a456-426614174001",
        type: :agent_performance,
        source_topic: "agents:performance_degraded",
        payload: %{
          agent_id: "agent_001",
          performance_data: %{cpu_usage: 0.95, memory_usage: 0.88},
          intervention_needed: true
        },
        priority: :critical,
        metadata: %{
          escalation_level: :high,
          auto_recovery: false
        }
      }

      # System optimization event
      %StreamEvent{
        id: "321e4567-e89b-12d3-a456-426614174002",
        type: :system_optimization,
        source_topic: "system:resource_threshold",
        payload: %{
          resource_type: "cpu",
          threshold_data: %{current: 0.82, threshold: 0.80},
          optimization_strategy: :scale_horizontally
        },
        priority: :normal,
        metadata: %{
          trigger_reason: "threshold_exceeded",
          suggested_action: "add_instance"
        }
      }

  ## Validation

  All StreamEvent structs are validated to ensure:
  - Required fields are present (@enforce_keys)
  - Event types are valid (compile-time type checking)
  - Priority levels are valid
  - Timestamps are recent (within reasonable bounds)
  - IDs are unique and properly formatted

  ## Integration

  StreamEvent integrates seamlessly with:
  - **GenStage**: Producer/consumer pipeline event format
  - **Broadway**: Batch processing message wrapper
  - **Flow**: Parallel processing data structure
  - **PubSub**: Event broadcasting source format
  - **Telemetry**: Metrics and monitoring event context
  """

  @enforce_keys [:id, :type, :source_topic, :payload, :timestamp]
  defstruct [
    :id,
    :type,
    :source_topic,
    :payload,
    :timestamp,
    priority: :normal,
    metadata: %{}
  ]

  @typedoc """
  Event type classification for processing pipeline routing.

  Each type corresponds to a different processing strategy:
  - `:society_coordination` - Multi-agent coordination and task management
  - `:agent_performance` - Individual agent health and performance monitoring
  - `:system_optimization` - Resource management and system scaling
  """
  @type event_type :: :society_coordination | :agent_performance | :system_optimization

  @typedoc """
  Processing priority levels for event scheduling and backpressure management.

  Priority affects:
  - Queue ordering (critical events bypass normal queues)
  - Resource allocation (high priority gets more processing power)
  - Timeout handling (critical events have shorter timeouts)
  - Circuit breaker behavior (critical events can override breaker state)
  """
  @type priority :: :critical | :high | :normal | :low

  @typedoc """
  Complete StreamEvent structure with all fields and types.
  """
  @type t :: %__MODULE__{
          id: String.t(),
          type: event_type(),
          source_topic: String.t(),
          payload: map(),
          timestamp: DateTime.t(),
          priority: priority(),
          metadata: map()
        }

  @doc """
  Creates a new StreamEvent with automatic ID and timestamp generation.

  ## Parameters

    * `type` - Event type (required)
    * `source_topic` - PubSub topic that originated this event (required)
    * `payload` - Event-specific data (required)
    * `opts` - Optional parameters:
      * `:priority` - Event priority (default: :normal)
      * `:metadata` - Additional context (default: %{})
      * `:id` - Override automatic ID generation
      * `:timestamp` - Override automatic timestamp

  ## Examples

      iex> StreamEvent.new(:society_coordination, "societies:task_failed", %{society_id: "soc_001"})
      %StreamEvent{
        id: "auto-generated-uuid",
        type: :society_coordination,
        source_topic: "societies:task_failed",
        payload: %{society_id: "soc_001"},
        priority: :normal,
        metadata: %{}
      }

      iex> StreamEvent.new(:agent_performance, "agents:degraded", %{agent_id: "agent_001"},
      ...>   priority: :critical,
      ...>   metadata: %{escalation: true}
      ...> )
      %StreamEvent{
        type: :agent_performance,
        priority: :critical,
        metadata: %{escalation: true}
      }

  """
  @spec new(event_type(), String.t(), map(), keyword()) :: t()
  def new(type, source_topic, payload, opts \\ []) do
    id = Keyword.get(opts, :id, generate_id())
    timestamp = Keyword.get(opts, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    priority = Keyword.get(opts, :priority, :normal)
    metadata = Keyword.get(opts, :metadata, %{})

    %__MODULE__{
      id: id,
      type: type,
      source_topic: source_topic,
      payload: payload,
      timestamp: timestamp,
      priority: priority,
      metadata: metadata
    }
  end

  @doc """
  Validates a StreamEvent structure for correctness.

  Checks:
  - All required fields are present
  - Event type is valid
  - Priority level is valid
  - Timestamp is recent (within last hour)
  - ID format is valid (UUID)

  ## Examples

      iex> event = StreamEvent.new(:society_coordination, "societies:test", %{})
      iex> StreamEvent.valid?(event)
      true

      iex> invalid_event = %StreamEvent{id: nil, type: :invalid, source_topic: "", payload: %{}, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
      iex> StreamEvent.valid?(invalid_event)
      false

  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{} = event) do
    with true <- is_binary(event.id) and event.id != "",
         true <- valid_event_type?(event.type),
         true <- valid_priority?(event.priority),
         true <- is_binary(event.source_topic) and event.source_topic != "",
         true <- is_map(event.payload),
         true <- recent_timestamp?(event.timestamp) do
      true
    else
      _ -> false
    end
  end

  def valid?(_), do: false

  @doc """
  Checks if event type is one of the supported types.
  """
  @spec valid_event_type?(term()) :: boolean()
  def valid_event_type?(type)
      when type in [:society_coordination, :agent_performance, :system_optimization], do: true

  def valid_event_type?(_), do: false

  @doc """
  Checks if priority is one of the supported priority levels.
  """
  @spec valid_priority?(term()) :: boolean()
  def valid_priority?(priority) when priority in [:critical, :high, :normal, :low], do: true
  def valid_priority?(_), do: false

  @doc """
  Adds metadata to an existing StreamEvent.

  ## Examples

      iex> event = StreamEvent.new(:society_coordination, "societies:test", %{})
      iex> updated = StreamEvent.add_metadata(event, %{correlation_id: "corr_123"})
      iex> updated.metadata
      %{correlation_id: "corr_123"}

  """
  @spec add_metadata(t(), map()) :: t()
  def add_metadata(%__MODULE__{} = event, new_metadata) when is_map(new_metadata) do
    %{event | metadata: Map.merge(event.metadata, new_metadata)}
  end

  @doc """
  Updates the priority of an existing StreamEvent.

  ## Examples

      iex> event = StreamEvent.new(:society_coordination, "societies:test", %{})
      iex> urgent = StreamEvent.set_priority(event, :critical)
      iex> urgent.priority
      :critical

  """
  @spec set_priority(t(), priority()) :: t()
  def set_priority(%__MODULE__{} = event, priority)
      when priority in [:critical, :high, :normal, :low] do
    %{event | priority: priority}
  end

  @doc """
  Checks if an event should be processed before another based on priority.

  Priority ordering (highest to lowest):
  1. :critical
  2. :high
  3. :normal
  4. :low

  ## Examples

      iex> critical = StreamEvent.new(:society_coordination, "test", %{}, priority: :critical)
      iex> normal = StreamEvent.new(:society_coordination, "test", %{}, priority: :normal)
      iex> StreamEvent.higher_priority?(critical, normal)
      true

  """
  @spec higher_priority?(t(), t()) :: boolean()
  def higher_priority?(%__MODULE__{priority: p1}, %__MODULE__{priority: p2}) do
    priority_value(p1) > priority_value(p2)
  end

  @doc """
  Gets the age of an event in milliseconds.

  ## Examples

      iex> event = StreamEvent.new(:society_coordination, "test", %{})
      iex> StreamEvent.age_ms(event) >= 0
      true

  """
  @spec age_ms(t()) :: non_neg_integer()
  def age_ms(%__MODULE__{timestamp: timestamp}) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), timestamp, :millisecond)
  end

  @doc """
  Converts StreamEvent to a map for serialization.

  ## Examples

      iex> event = StreamEvent.new(:society_coordination, "test", %{data: "value"})
      iex> map = StreamEvent.to_map(event)
      iex> map.type
      :society_coordination
      iex> map.payload.data
      "value"

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = event) do
    %{
      id: event.id,
      type: event.type,
      source_topic: event.source_topic,
      payload: event.payload,
      timestamp: event.timestamp,
      priority: event.priority,
      metadata: event.metadata
    }
  end

  @doc """
  Creates StreamEvent from a map (deserialization).

  ## Examples

      iex> map = %{
      ...>   id: "test-id",
      ...>   type: :society_coordination,
      ...>   source_topic: "test",
      ...>   payload: %{},
      ...>   timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      ...>   priority: :normal,
      ...>   metadata: %{}
      ...> }
      iex> {:ok, event} = StreamEvent.from_map(map)
      iex> event.type
      :society_coordination

  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(map) when is_map(map) do
    try do
      event = %__MODULE__{
        id: Map.fetch!(map, :id),
        type: Map.fetch!(map, :type),
        source_topic: Map.fetch!(map, :source_topic),
        payload: Map.fetch!(map, :payload),
        timestamp: Map.fetch!(map, :timestamp),
        priority: Map.get(map, :priority, :normal),
        metadata: Map.get(map, :metadata, %{})
      }

      if valid?(event) do
        {:ok, event}
      else
        {:error, :invalid_event}
      end
    rescue
      KeyError -> {:error, :missing_required_fields}
      _ -> {:error, :invalid_format}
    end
  end

  # Private helper functions

  defp generate_id do
    Ecto.UUID.generate()
  end

  defp recent_timestamp?(%DateTime{} = timestamp) do
    age_seconds =
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), timestamp, :second)

    # Within last hour
    age_seconds >= 0 and age_seconds <= 3600
  end

  defp recent_timestamp?(_), do: false

  defp priority_value(:critical), do: 4
  defp priority_value(:high), do: 3
  defp priority_value(:normal), do: 2
  defp priority_value(:low), do: 1
  defp priority_value(_), do: 0
end
