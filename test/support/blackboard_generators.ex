defmodule Test.Support.BlackboardGenerators do
  @moduledoc """
  Property-based test generators for Blackboard domain types.

  Provides StreamData generators for creating valid and invalid instances
  of Blackboard domain objects for comprehensive property testing.
  """

  use ExUnitProperties
  import StreamData
  alias Prismatic.Blackboard.Types.{Activation, Event, Frame, Meta, Provenance, Transcript}

  ## Frame Generators

  @doc """
  Generator for valid frame IDs.
  """
  def frame_id do
    one_of([
      # UUID-style IDs
      string(:alphanumeric, min_length: 8, max_length: 36),
      # Timestamp-based IDs
      bind(positive_integer(), fn timestamp ->
        "frame-#{timestamp}-#{:rand.uniform(1000)}"
      end),
      # Semantic IDs
      bind({atom(:alphanumeric), positive_integer()}, fn {prefix, num} ->
        "#{prefix}-#{num}"
      end)
    ])
  end

  @doc """
  Generator for frame types.
  """
  def frame_type do
    one_of([
      constant(:user_input),
      constant(:sensor_data),
      constant(:text_analysis),
      constant(:weather_response),
      constant(:error_report),
      constant(:system_event),
      constant(:knowledge_extraction),
      constant(:decision_output),
      # Custom types for property testing
      atom(:alphanumeric)
    ])
  end

  @doc """
  Generator for frame levels.
  """
  def frame_level do
    one_of([
      constant(:raw),
      constant(:features),
      constant(:analysis),
      constant(:decisions)
    ])
  end

  @doc """
  Generator for frame slots (content data).
  """
  def frame_slots do
    one_of([
      # Empty slots
      constant(%{}),
      # Simple key-value pairs
      map_of(string(:alphanumeric, min_length: 1, max_length: 20),
             one_of([string(:printable), integer(), float(), boolean()])),
      # Common slot patterns
      fixed_map(%{
        "text" => string(:printable, max_length: 1000),
        "user_id" => string(:alphanumeric, min_length: 3, max_length: 20),
        "timestamp" => datetime_string()
      }),
      fixed_map(%{
        "value" => float(),
        "unit" => one_of(["celsius", "fahrenheit", "kelvin", "meters", "feet"]),
        "sensor_id" => positive_integer()
      }),
      fixed_map(%{
        "intent" => one_of(["weather_query", "information_request", "command"]),
        "entities" => list_of(string(:alphanumeric), max_length: 5),
        "confidence" => float(min: 0.0, max: 1.0)
      })
    ])
  end

  @doc """
  Generator for frame tags.
  """
  def frame_tags do
    list_of(atom(:alphanumeric), max_length: 10)
  end

  @doc """
  Generator for valid Frame structs.
  """
  def frame do
    bind({frame_id(), frame_type(), frame_level(), frame_slots(), frame_tags()},
         fn {id, type, level, slots, tags} ->
      constant(%Frame{
        id: id,
        type: type,
        level: level,
        slots: slots,
        tags: tags,
        meta: %Meta{
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
          version: 1,
          source: "test_generator"
        },
        provenance: %Provenance{
          session_id: "test-session-#{:rand.uniform(1000)}",
          user_id: "test-user",
          trace_id: "trace-#{:rand.uniform(1000)}"
        }
      })
    end)
  end

  ## Activation Generators

  @doc """
  Generator for activation IDs.
  """
  def activation_id do
    bind(positive_integer(), fn id ->
      "activation-#{id}"
    end)
  end

  @doc """
  Generator for Knowledge Source IDs.
  """
  def ks_id do
    one_of([
      constant(:weather_ks),
      constant(:text_analysis_ks),
      constant(:example_ks),
      constant(:decision_ks),
      atom(:alphanumeric)
    ])
  end

  @doc """
  Generator for activation status.
  """
  def activation_status do
    one_of([
      constant(:pending),
      constant(:running),
      constant(:completed),
      constant(:failed),
      constant(:timeout),
      constant(:cancelled)
    ])
  end

  @doc """
  Generator for salience values.
  """
  def salience do
    float(min: 0.0, max: 1.0)
  end

  @doc """
  Generator for execution results.
  """
  def execution_result do
    one_of([
      # Success with output frames
      bind(list_of(frame(), max_length: 3), fn output_frames ->
        constant({:ok, %{
          output_frames: output_frames,
          execution_time_ms: :rand.uniform(1000),
          memory_used_kb: :rand.uniform(10_000)
        }})
      end),
      # Errors
      bind(string(:printable, max_length: 200), fn error_msg ->
        constant({:error, error_msg})
      end),
      # Timeout
      constant({:error, :timeout})
    ])
  end

  @doc """
  Generator for valid Activation structs.
  """
  def activation do
    bind({activation_id(), ks_id(), frame_id(), salience(), activation_status()},
         fn {id, ks_id, frame_id, salience, status} ->
      constant(%Activation{
        id: id,
        ks_id: ks_id,
        frame_id: frame_id,
        salience: salience,
        status: status,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        started_at: if(status != :pending, do: DateTime.utc_now() |> DateTime.truncate(:second)),
        completed_at: if(status in [:completed, :failed, :timeout], do: DateTime.utc_now() |> DateTime.truncate(:second)),
        result: if(status == :completed, do: {:ok, %{output_frames: []}}, else: nil)
      })
    end)
  end

  ## Transcript Generators

  @doc """
  Generator for transcript IDs.
  """
  def transcript_id do
    bind(positive_integer(), fn id ->
      "transcript-#{id}"
    end)
  end

  @doc """
  Generator for session IDs.
  """
  def session_id do
    bind(positive_integer(), fn id ->
      "session-#{id}"
    end)
  end

  @doc """
  Generator for valid Transcript structs.
  """
  def transcript do
    bind({transcript_id(), session_id(), list_of(activation(), max_length: 5)},
         fn {id, session_id, activations} ->
      constant(%Transcript{
        id: id,
        session_id: session_id,
        activations: activations,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        completed_at: if(Enum.all?(activations, &(&1.status in [:completed, :failed])),
                        do: DateTime.utc_now() |> DateTime.truncate(:second)),
        metadata: %{
          total_activations: length(activations),
          successful_activations: Enum.count(activations, &(&1.status == :completed)),
          total_execution_time_ms: Enum.sum(Enum.map(activations, fn _ -> :rand.uniform(500) end))
        }
      })
    end)
  end

  ## Event Generators

  @doc """
  Generator for event types.
  """
  def event_type do
    one_of([
      constant(:frame_created),
      constant(:frame_updated),
      constant(:frame_deleted),
      constant(:activation_started),
      constant(:activation_completed),
      constant(:activation_failed),
      constant(:ks_registered),
      constant(:ks_unregistered),
      constant(:system_started),
      constant(:system_stopped),
      atom(:alphanumeric)
    ])
  end

  @doc """
  Generator for event data.
  """
  def event_data do
    map_of(
      string(:alphanumeric, min_length: 1, max_length: 20),
      one_of([string(:printable), integer(), float(), boolean(), list_of(string(:alphanumeric))])
    )
  end

  @doc """
  Generator for valid Event structs.
  """
  def event do
    bind({event_type(), event_data()}, fn {type, data} ->
      constant(%Event{
        type: type,
        data: data,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: "blackboard_system",
        correlation_id: "event-#{:rand.uniform(10000)}"
      })
    end)
  end

  ## Knowledge Source Generators

  @doc """
  Generator for precondition patterns.
  """
  def precondition_pattern do
    one_of([
      "type: :user_input",
      "level: :raw",
      "tag: :weather",
      "content contains 'urgent'",
      "type in [:sensor_data, :user_input]",
      "level: :features AND tag: :analysis",
      bind(frame_type(), fn type -> "type: :#{type}" end),
      bind(frame_level(), fn level -> "level: :#{level}" end)
    ])
  end

  @doc """
  Generator for Knowledge Source configuration.
  """
  def ks_config do
    fixed_map(%{
      enabled: boolean(),
      salience: salience(),
      max_retries: integer(min: 0, max: 5),
      timeout_ms: integer(min: 1000, max: 30_000),
      priority: one_of([:low, :normal, :high, :critical])
    })
  end

  ## Invalid Generators (for negative testing)

  @doc """
  Generator for invalid frame data to test error handling.
  """
  def invalid_frame do
    one_of([
      # Missing required fields
      constant(%{}),
      constant(%{id: "test"}),
      constant(%{type: :invalid}),
      # Invalid field types
      constant(%Frame{id: nil, type: :test, level: :raw}),
      constant(%Frame{id: "test", type: "invalid_string", level: :raw}),
      constant(%Frame{id: "test", type: :test, level: "invalid_string"}),
      # Invalid field values
      bind(string(:alphanumeric), fn id ->
        constant(%Frame{
          id: id,
          type: :test,
          level: :invalid_level,
          slots: "not_a_map",
          tags: "not_a_list"
        })
      end)
    ])
  end

  @doc """
  Generator for invalid activation data.
  """
  def invalid_activation do
    one_of([
      constant(%{}),
      constant(%Activation{id: nil}),
      constant(%Activation{ks_id: "invalid_string"}),
      constant(%Activation{salience: 1.5}),  # > 1.0
      constant(%Activation{salience: -0.1}), # < 0.0
      constant(%Activation{status: :invalid_status})
    ])
  end

  ## Helper Generators

  @doc """
  Generator for datetime strings in ISO8601 format.
  """
  def datetime_string do
    bind(positive_integer(), fn timestamp ->
      DateTime.from_unix!(timestamp, :second) |> DateTime.to_iso8601()
    end)
  end

  @doc """
  Generator for realistic text content.
  """
  def realistic_text do
    one_of([
      "What is the weather like today?",
      "Please analyze the quarterly sales data",
      "Emergency: System temperature is critical",
      "User login successful for account 12345",
      "Processing batch job #456 completed",
      bind({string(:alphanumeric), string(:alphanumeric)}, fn {word1, word2} ->
        "#{word1} #{word2} analysis request"
      end)
    ])
  end

  @doc """
  Generator for JSON-serializable data structures.
  """
  def json_serializable do
    tree(
      one_of([string(:printable), integer(), float(), boolean(), constant(nil)]),
      fn leaf ->
        one_of([
          list_of(leaf, max_length: 5),
          map_of(string(:alphanumeric, min_length: 1, max_length: 10), leaf, max_length: 5)
        ])
      end,
      max_depth: 3
    )
  end

  ## Composite Generators

  @doc """
  Generator for complete blackboard scenarios with multiple related entities.
  """
  def blackboard_scenario do
    bind({
      list_of(frame(), min_length: 1, max_length: 5),
      list_of(ks_id(), min_length: 1, max_length: 3),
      session_id()
    }, fn {frames, ks_ids, session_id} ->
      # Create activations for each frame-ks combination
      activations = for frame <- frames,
                        ks_id <- ks_ids,
                        # Not all KS will activate for all frames
                        :rand.uniform() < 0.7 do
        %Activation{
          id: "activation-#{:rand.uniform(10000)}",
          ks_id: ks_id,
          frame_id: frame.id,
          salience: :rand.uniform(),
          status: Enum.random([:pending, :running, :completed, :failed]),
          created_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end

      transcript = %Transcript{
        id: "transcript-#{:rand.uniform(1000)}",
        session_id: session_id,
        activations: activations,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      constant(%{
        frames: frames,
        activations: activations,
        transcript: transcript,
        session_id: session_id
      })
    end)
  end

  @doc """
  Generator for performance test scenarios with configurable load.
  """
  def performance_scenario(frame_count \\ 100, ks_count \\ 10) do
    bind({
      list_of(frame(), length: frame_count),
      list_of(ks_id(), length: ks_count)
    }, fn {frames, ks_ids} ->
      constant(%{
        frames: frames,
        ks_ids: ks_ids,
        expected_activations: frame_count * ks_count * 0.3  # Assume 30% activation rate
      })
    end)
  end

  ## Validation Helpers

  @doc """
  Validates that a frame conforms to the expected structure.
  """
  def valid_frame?(%Frame{} = frame) do
    is_binary(frame.id) and
    is_atom(frame.type) and
    frame.level in [:raw, :features, :analysis, :decisions] and
    is_map(frame.slots) and
    is_list(frame.tags) and
    Enum.all?(frame.tags, &is_atom/1) and
    %DateTime{} = frame.meta.created_at and
    is_binary(frame.meta.source)
  rescue
    _ -> false
  end

  def valid_frame?(_), do: false

  @doc """
  Validates that an activation conforms to the expected structure.
  """
  def valid_activation?(%Activation{} = activation) do
    is_binary(activation.id) and
    is_atom(activation.ks_id) and
    is_binary(activation.frame_id) and
    is_number(activation.salience) and
    activation.salience >= 0.0 and
    activation.salience <= 1.0 and
    activation.status in [:pending, :running, :completed, :failed, :timeout, :cancelled] and
    %DateTime{} = activation.created_at
  rescue
    _ -> false
  end

  def valid_activation?(_), do: false

  @doc """
  Validates that a transcript conforms to the expected structure.
  """
  def valid_transcript?(%Transcript{} = transcript) do
    is_binary(transcript.id) and
    is_binary(transcript.session_id) and
    is_list(transcript.activations) and
    Enum.all?(transcript.activations, &valid_activation?/1) and
    %DateTime{} = transcript.created_at
  rescue
    _ -> false
  end

  def valid_transcript?(_), do: false
end
