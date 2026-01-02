defmodule PrismaticClaude.API.Replay do
  @moduledoc """
  🎬 Replay Logger - Universal Request/Response Recording

  Records every API interaction in a standardized replay format that enables:
  - **Perfect Reproduction**: Every request can be replayed exactly
  - **Organism Learning**: All interactions feed back into organism memory
  - **Debugging**: Complete audit trail for troubleshooting
  - **Analytics**: Usage patterns and performance metrics

  ## Replay Format

  Each request creates a replay log with stable `request_id` containing:
  - Route and protocol information
  - Complete input/output data
  - Timing and performance metrics
  - MCP switches and routing decisions
  - Error details and recovery actions

  The organism uses this data to learn and evolve its responses over time.
  """

  alias PrismaticClaude.API.BlackboardAdapter, as: BB

  require Logger

  @doc """
  Starts a new replay session for an API request.
  Returns the request_id for subsequent replay operations.
  """
  @spec start(String.t(), map()) :: String.t()
  @doc """
  Executes start.

    iex> PrismaticClaude.API.Replay.start(arg_1, arg_1)
    result

    iex> PrismaticClaude.API.Replay.start(arg_2, arg_2)
    result

    iex> PrismaticClaude.API.Replay.start(arg_3, arg_3)
    result
  """
  def start(route, metadata) do
    request_id = Map.get(metadata, :request_id) || PrismaticClaude.UuidV4.uuid4()

    replay_data = %{
      request_id: request_id,
      route: route,
      protocol: determine_protocol(route),
      tenant: Map.get(metadata, :tenant),
      model: Map.get(metadata, :model),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      input: sanitize_input(Map.get(metadata, :input, %{})),
      frames: [],
      status: :started,
      version: "1.0"
    }

    case BB.put(:replay, request_id, replay_data) do
      :ok ->
        :telemetry.execute([:replay, :session, :start], %{}, %{
          request_id: request_id,
          route: route,
          protocol: replay_data.protocol
        })

        Logger.debug("Started replay session #{request_id} for #{route}")

      :error ->
        Logger.error("Failed to start replay session #{request_id}")
    end

    request_id
  end

  @doc """
  Records a frame/chunk of the response stream.
  Each frame represents a piece of the streaming response.
  """
  @spec frame(String.t(), map()) :: :ok | :error
  @doc """
  Executes frame.

    iex> PrismaticClaude.API.Replay.frame("id_1", arg_1)
    result

    iex> PrismaticClaude.API.Replay.frame("id_2", arg_2)
    result

    iex> PrismaticClaude.API.Replay.frame("id_3", arg_3)
    result
  """
  def frame(request_id, frame_data) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    frame = %{
      frame_id: PrismaticClaude.UuidV4.uuid4(),
      timestamp: timestamp,
      data: sanitize_frame_data(frame_data),
      sequence: System.unique_integer([:positive])
    }

    # For now, append frames by updating the replay record
    # In production, this could be optimized with a proper append mechanism
    case BB.get(:replay, request_id) do
      nil ->
        Logger.warning("Cannot add frame to non-existent replay session #{request_id}")
        :error

      existing_replay ->
        # Convert string keys to atoms for manipulation
        replay_data = atomify_keys(existing_replay)

        updated_replay =
          replay_data
          |> Map.put(:frames, [frame | replay_data.frames])
          |> Map.put(:last_frame_at, timestamp)
          |> Map.put(:status, :streaming)

        case BB.put(:replay, request_id, updated_replay) do
          :ok ->
            :telemetry.execute(
              [:replay, :frame, :recorded],
              %{
                frame_size: estimate_size(frame_data)
              },
              %{
                request_id: request_id,
                frame_count: length(updated_replay.frames)
              }
            )

            :ok

          :error ->
            Logger.error("Failed to record frame for replay session #{request_id}")
            :error
        end
    end
  end

  @doc """
  Completes a replay session with final metadata and usage statistics.
  """
  @spec finish(String.t(), map()) :: :ok | :error
  @doc """
  Executes finish.

    iex> PrismaticClaude.API.Replay.finish("id_1", arg_1)
    result

    iex> PrismaticClaude.API.Replay.finish("id_2", arg_2)
    result

    iex> PrismaticClaude.API.Replay.finish("id_3", arg_3)
    result
  """
  def finish(request_id, completion_metadata) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    case BB.get(:replay, request_id) do
      nil ->
        Logger.warning("Cannot finish non-existent replay session #{request_id}")
        :error

      existing_replay ->
        # Convert string keys to atoms for manipulation
        replay_data = atomify_keys(existing_replay)
        # Reverse frames to get chronological order
        ordered_frames = Enum.reverse(replay_data.frames)

        completed_replay =
          replay_data
          |> Map.put(:finished_at, timestamp)
          |> Map.put(
            :duration_ms,
            calculate_duration(
              Map.get(replay_data, :started_at, Map.get(replay_data, "started_at")),
              timestamp
            )
          )
          |> Map.put(:usage, sanitize_usage(Map.get(completion_metadata, :usage, %{})))
          |> Map.put(:mcp_switches, Map.get(completion_metadata, :mcp_switches, []))
          |> Map.put(:error, Map.get(completion_metadata, :error))
          |> Map.put(:status, if(Map.get(completion_metadata, :error), do: :error, else: :completed))
          |> Map.put(:frames, ordered_frames)
          |> Map.put(:frame_count, length(ordered_frames))

        case BB.put(:replay, request_id, completed_replay) do
          :ok ->
            # Emit telemetry for completed session
            :telemetry.execute(
              [:replay, :session, :complete],
              %{
                duration_ms: completed_replay.duration_ms,
                frame_count: completed_replay.frame_count,
                input_tokens: get_usage_tokens(completed_replay.usage, :prompt),
                output_tokens: get_usage_tokens(completed_replay.usage, :completion)
              },
              %{
                request_id: request_id,
                route: completed_replay.route,
                status: completed_replay.status,
                tenant: completed_replay.tenant,
                model: completed_replay.model
              }
            )

            # Feed replay data back to organism for learning
            feed_to_organism_memory(completed_replay)

            Logger.debug(
              "Completed replay session #{request_id} (#{completed_replay.duration_ms}ms, #{completed_replay.frame_count} frames)"
            )

            :ok

          :error ->
            Logger.error("Failed to complete replay session #{request_id}")
            :error
        end
    end
  end

  @doc """
  Retrieves a replay session by request_id.
  """
  @spec get(String.t()) :: map() | nil
  @doc """
  Executes get.

    iex> PrismaticClaude.API.Replay.get("id_1")
    result

    iex> PrismaticClaude.API.Replay.get("id_2")
    result

    iex> PrismaticClaude.API.Replay.get("id_3")
    result
  """
  def get(request_id) do
    BB.get(:replay, request_id)
  end

  @doc """
  Lists recent replay sessions with optional filtering.
  """
  @spec list_recent(keyword()) :: [map()]
  @doc """
  Lists recent.

    iex> PrismaticClaude.API.Replay.list_recent(arg_1)
    [...]

    iex> PrismaticClaude.API.Replay.list_recent(arg_2)
    [...]

    iex> PrismaticClaude.API.Replay.list_recent(arg_3)
    [...]
  """
  def list_recent(_opts \\ []) do
    # This is a placeholder - in production you'd want proper indexing
    # For now, return empty list since we don't have a scan mechanism
    []
  end

  @doc """
  Analyzes replay data for patterns and insights.
  """
  @spec analyze(String.t()) :: map()
  @doc """
  Executes analyze.

    iex> PrismaticClaude.API.Replay.analyze("id_1")
    result

    iex> PrismaticClaude.API.Replay.analyze("id_2")
    result

    iex> PrismaticClaude.API.Replay.analyze("id_3")
    result
  """
  def analyze(request_id) do
    case get(request_id) do
      nil ->
        %{error: :not_found}

      replay ->
        %{
          request_id: request_id,
          performance: analyze_performance(replay),
          patterns: analyze_patterns(replay),
          quality: analyze_quality(replay),
          organism_impact: analyze_organism_impact(replay)
        }
    end
  end

  # ===== Private Functions =====

  defp determine_protocol(route) do
    cond do
      String.starts_with?(route, "/v1/") -> :openai
      String.starts_with?(route, "/api/") -> :ollama
      true -> :unknown
    end
  end

  defp sanitize_input(input) when is_map(input) do
    # Remove sensitive data and limit size
    input
    |> Map.drop([:api_key, :authorization, :secret])
    |> limit_map_size(1000)
  end

  defp sanitize_input(input), do: input

  defp sanitize_frame_data(frame_data) when is_map(frame_data) do
    # Limit frame data size to prevent memory issues
    limit_map_size(frame_data, 10_000)
  end

  defp sanitize_frame_data(frame_data), do: frame_data

  defp sanitize_usage(usage) when is_map(usage) do
    # Ensure usage data is in expected format
    %{
      prompt_tokens: get_integer(usage, :prompt_tokens, 0),
      completion_tokens: get_integer(usage, :completion_tokens, 0),
      total_tokens: get_integer(usage, :total_tokens, 0)
    }
  end

  defp sanitize_usage(_), do: %{prompt_tokens: 0, completion_tokens: 0, total_tokens: 0}

  defp limit_map_size(map, max_chars) when is_map(map) do
    serialized = Jason.encode!(map)

    if String.length(serialized) > max_chars do
      # Truncate large data
      truncated = String.slice(serialized, 0, max_chars - 20) <> "...[TRUNCATED]"

      case Jason.decode(truncated) do
        {:ok, result} -> result
        _ -> %{truncated: true, original_size: String.length(serialized)}
      end
    else
      map
    end
  end

  defp limit_map_size(data, _max_chars), do: data

  defp get_integer(map, key, default) do
    case Map.get(map, key, default) do
      value when is_integer(value) -> value
      value when is_binary(value) -> String.to_integer(value)
      _ -> default
    end
  rescue
    _ -> default
  end

  defp calculate_duration(start_time, end_time) do
    # Ensure both are DateTime structs
    start_dt = parse_datetime(start_time)
    end_dt = parse_datetime(end_time)

    DateTime.diff(end_dt, start_dt, :millisecond)
  end

  defp get_usage_tokens(usage, type) do
    case type do
      :prompt -> Map.get(usage, :prompt_tokens, 0)
      :completion -> Map.get(usage, :completion_tokens, 0)
      :total -> Map.get(usage, :total_tokens, 0)
    end
  end

  defp estimate_size(data) do
    try do
      data |> Jason.encode!() |> byte_size()
    rescue
      _ -> 0
    end
  end

  defp feed_to_organism_memory(replay) do
    # Feed replay data back to organism for learning
    if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
      try do
        # Create a TaskContext from the replay for organism learning
        task_context = replay_to_task_context(replay)

        # Record in organism memory for pattern learning
        PrismaticClaude.Blackboard.record_nutrient_entry(task_context)

        # Record response quality for organism evolution
        if replay.status == :completed do
          quality_score = estimate_response_quality(replay)

          PrismaticClaude.Blackboard.record_response_archive(
            replay.request_id,
            %{
              content: extract_response_content(replay),
              agent: replay.model,
              latency_ms: replay.duration_ms,
              metadata: %{
                route: replay.route,
                protocol: replay.protocol,
                usage: replay.usage
              }
            },
            quality_score
          )
        end

        Logger.debug("Fed replay #{replay.request_id} to organism memory")
      rescue
        error ->
          Logger.error("Failed to feed replay to organism memory: #{inspect(error)}")
      end
    end
  end

  defp replay_to_task_context(replay) do
    # Convert replay data to TaskContext for organism learning
    content = %{
      messages: extract_messages(replay.input),
      prompt: extract_prompt(replay.input),
      model: replay.model,
      route: replay.route
    }

    %PrismaticClaude.TaskContext{
      uuid: replay.request_id,
      content: content,
      origin: to_string(replay.protocol),
      purpose: determine_purpose(replay.route),
      temperature: extract_temperature(replay.input),
      metadata: %{
        replay: true,
        duration_ms: replay.duration_ms,
        frame_count: replay.frame_count,
        usage: replay.usage,
        mcp_switches: replay.mcp_switches
      },
      traces: [],
      created_at: replay.started_at,
      completed_at: replay.finished_at
    }
  end

  defp extract_messages(input) when is_map(input) do
    Map.get(input, :messages) || []
  end

  defp extract_messages(_), do: []

  defp extract_prompt(input) when is_map(input) do
    Map.get(input, :prompt) || ""
  end

  defp extract_prompt(_), do: ""

  defp extract_temperature(input) when is_map(input) do
    case Map.get(input, :opts) do
      %{temperature: temp} when is_number(temp) -> temp
      _ -> 0.7
    end
  end

  defp extract_temperature(_), do: 0.7

  defp determine_purpose(route) do
    cond do
      String.contains?(route, "chat") -> "chat"
      String.contains?(route, "completion") -> "generate"
      String.contains?(route, "embedding") -> "embeddings"
      true -> "generate"
    end
  end

  defp estimate_response_quality(replay) do
    # Simple quality estimation based on replay characteristics
    base_quality = 0.5

    # Faster responses are generally better (up to a point)
    speed_bonus =
      case replay.duration_ms do
        ms when ms <= 1000 -> 0.2
        ms when ms <= 3000 -> 0.1
        ms when ms <= 10000 -> 0.0
        _ -> -0.1
      end

    # More output tokens suggest more complete responses
    output_tokens = Map.get(replay.usage, :completion_tokens, 0)
    output_bonus = min(output_tokens / 1000, 0.2)

    # No errors is good
    error_penalty = if replay.error, do: -0.3, else: 0.0

    # MCP switches suggest intelligent routing
    mcp_bonus = if replay.mcp_switches != [], do: 0.1, else: 0.0

    quality = base_quality + speed_bonus + output_bonus + error_penalty + mcp_bonus
    max(0.0, min(1.0, quality))
  end

  defp extract_response_content(replay) do
    # Extract the actual response content from frames
    frames = replay.frames || []

    content_parts =
      frames
      |> Enum.map(fn frame ->
        case frame.data do
          %{choices: [%{delta: %{content: content}} | _]} when is_binary(content) ->
            content

          %{response: response} when is_binary(response) ->
            response

          %{content: content} when is_binary(content) ->
            content

          _ ->
            ""
        end
      end)
      |> Enum.filter(&(&1 != ""))

    Enum.join(content_parts, "")
  end

  # Analysis functions
  defp analyze_performance(replay) do
    %{
      duration_ms: replay.duration_ms,
      frames_per_second:
        if(replay.duration_ms > 0, do: replay.frame_count * 1000 / replay.duration_ms, else: 0),
      tokens_per_second: calculate_tokens_per_second(replay),
      efficiency_score: calculate_efficiency_score(replay)
    }
  end

  defp analyze_patterns(replay) do
    %{
      protocol: replay.protocol,
      model_usage: replay.model,
      input_pattern: analyze_input_pattern(replay.input),
      response_pattern: analyze_response_pattern(replay.frames),
      routing_complexity: length(replay.mcp_switches)
    }
  end

  defp analyze_quality(replay) do
    %{
      success: replay.status == :completed,
      error_type: replay.error,
      response_quality: estimate_response_quality(replay),
      completeness: calculate_completeness(replay),
      consistency: calculate_consistency(replay)
    }
  end

  defp analyze_organism_impact(replay) do
    %{
      learning_value: calculate_learning_value(replay),
      pattern_novelty: calculate_pattern_novelty(replay),
      evolution_potential: calculate_evolution_potential(replay)
    }
  end

  defp calculate_tokens_per_second(replay) do
    output_tokens = Map.get(replay.usage, :completion_tokens, 0)
    if replay.duration_ms > 0, do: output_tokens * 1000 / replay.duration_ms, else: 0
  end

  defp calculate_efficiency_score(replay) do
    # Simple efficiency based on tokens per millisecond
    output_tokens = Map.get(replay.usage, :completion_tokens, 0)
    if replay.duration_ms > 0, do: min(output_tokens / replay.duration_ms, 1.0), else: 0.0
  end

  defp analyze_input_pattern(input) when is_map(input) do
    %{
      has_messages: is_list(Map.get(input, :messages)),
      has_prompt: is_binary(Map.get(input, :prompt)),
      complexity: estimate_input_complexity(input)
    }
  end

  defp analyze_input_pattern(_), do: %{complexity: 0}

  defp analyze_response_pattern(frames) when is_list(frames) do
    %{
      frame_count: length(frames),
      streaming_pattern: analyze_streaming_pattern(frames),
      content_distribution: analyze_content_distribution(frames)
    }
  end

  defp analyze_response_pattern(_), do: %{frame_count: 0}

  defp estimate_input_complexity(input) do
    # Simple complexity estimation
    messages = Map.get(input, :messages)
    prompt = Map.get(input, :prompt)
    message_count = if is_list(messages), do: length(messages), else: 0
    prompt_length = if is_binary(prompt), do: String.length(prompt), else: 0

    min(message_count * 0.1 + prompt_length / 1000, 1.0)
  end

  defp analyze_streaming_pattern(frames) do
    if length(frames) > 1 do
      intervals =
        frames
        |> Enum.map(& &1.timestamp)
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [t1, t2] -> DateTime.diff(t2, t1, :millisecond) end)

      %{
        avg_interval_ms: Enum.sum(intervals) / length(intervals),
        max_interval_ms: Enum.max(intervals),
        min_interval_ms: Enum.min(intervals)
      }
    else
      %{avg_interval_ms: 0, max_interval_ms: 0, min_interval_ms: 0}
    end
  end

  defp analyze_content_distribution(frames) do
    content_lengths =
      frames
      |> Enum.map(fn frame ->
        case frame.data do
          %{choices: [%{delta: %{content: content}} | _]} -> String.length(content || "")
          %{response: response} -> String.length(response || "")
          _ -> 0
        end
      end)

    if content_lengths != [] do
      %{
        avg_chunk_size: Enum.sum(content_lengths) / length(content_lengths),
        max_chunk_size: Enum.max(content_lengths),
        total_content_length: Enum.sum(content_lengths)
      }
    else
      %{avg_chunk_size: 0, max_chunk_size: 0, total_content_length: 0}
    end
  end

  defp calculate_completeness(replay) do
    # Completeness based on whether session finished properly
    case replay.status do
      :completed -> 1.0
      :error -> 0.0
      _ -> 0.5
    end
  end

  defp calculate_consistency(replay) do
    # Consistency based on frame intervals and patterns
    if replay.frame_count > 1 do
      # Placeholder - would analyze frame timing consistency
      0.8
    else
      1.0
    end
  end

  defp calculate_learning_value(replay) do
    # Learning value for organism evolution
    base_value = 0.5

    # Novel patterns have higher learning value
    novelty_bonus = if replay.mcp_switches != [], do: 0.2, else: 0.0

    # Successful completions are valuable
    success_bonus = if replay.status == :completed, do: 0.2, else: 0.0

    # Errors are also valuable for learning
    error_bonus = if replay.error, do: 0.1, else: 0.0

    min(base_value + novelty_bonus + success_bonus + error_bonus, 1.0)
  end

  defp calculate_pattern_novelty(replay) do
    # Pattern novelty estimation - placeholder
    case replay.protocol do
      :openai -> 0.3
      :ollama -> 0.4
      _ -> 0.5
    end
  end

  defp calculate_evolution_potential(replay) do
    # Evolution potential based on replay characteristics
    quality = estimate_response_quality(replay)
    performance = calculate_efficiency_score(replay)

    # Higher potential if there's room for improvement
    improvement_potential = 1.0 - (quality + performance) / 2
    min(improvement_potential + 0.1, 1.0)
  end

  # Helper to convert string keys to atoms for struct access
  defp atomify_keys(map) when is_map(map) do
    map
    |> Enum.map(fn
      {key, value} when is_binary(key) ->
        atom_key =
          try do
            String.to_existing_atom(key)
          rescue
            ArgumentError -> key
          end

        # Convert datetime strings to DateTime structs
        converted_value =
          case {atom_key, value} do
            {:started_at, datetime_string} when is_binary(datetime_string) ->
              parse_datetime(datetime_string)

            {:finished_at, datetime_string} when is_binary(datetime_string) ->
              parse_datetime(datetime_string)

            {:last_frame_at, datetime_string} when is_binary(datetime_string) ->
              parse_datetime(datetime_string)

            # Also check string keys in case conversion failed
            {"started_at", datetime_string} when is_binary(datetime_string) ->
              parse_datetime(datetime_string)

            {"finished_at", datetime_string} when is_binary(datetime_string) ->
              parse_datetime(datetime_string)

            {"last_frame_at", datetime_string} when is_binary(datetime_string) ->
              parse_datetime(datetime_string)

            # Convert status to atom
            {:status, status_string} when is_binary(status_string) ->
              safe_string_to_atom(status_string)

            {"status", status_string} when is_binary(status_string) ->
              safe_string_to_atom(status_string)

            _ ->
              atomify_keys(value)
          end

        {atom_key, converted_value}

      {key, value} ->
        {key, atomify_keys(value)}
    end)
    |> Enum.into(%{})
  end

  defp atomify_keys(list) when is_list(list) do
    Enum.map(list, &atomify_keys/1)
  end

  defp atomify_keys(value), do: value

  defp parse_datetime(datetime_string) when is_binary(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, datetime, _offset} -> datetime
      # Keep as string if parsing fails
      _error -> datetime_string
    end
  end

  defp parse_datetime(value), do: value

  # Memory Safety: Valid replay status atoms
  @valid_replay_statuses ~w(
    started streaming completed error paused cancelled
    pending in_progress failed success waiting timeout
  )a

  defp safe_string_to_atom(string) when is_binary(string) do
    # First try to match against known valid statuses
    normalized = String.downcase(string)

    matching_atom =
      Enum.find(@valid_replay_statuses, fn valid_atom ->
        Atom.to_string(valid_atom) == normalized
      end)

    if matching_atom do
      matching_atom
    else
      # Fall back to existing atom lookup (safe - doesn't create new atoms)
      try do
        String.to_existing_atom(string)
      rescue
        ArgumentError -> :unknown_status
      end
    end
  end

  defp safe_string_to_atom(value), do: value
end
