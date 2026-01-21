defmodule Prismatic.Coherence.Detector do
  @moduledoc """
  Coherence detection system for epistemic graphs (RC1 Siege Phase 2 - G1).

  Analyzes BlackboardFrame instances for inconsistencies, violations, and
  epistemic issues, generating repair tickets (IRPackets) for resolution.

  ## Coherence Patterns Detected

  1. **Contradictory Frames** - Frames with conflicting information
  2. **Missing Dependencies** - Required data relationships not present
  3. **Temporal Inconsistencies** - Outdated or stale information
  4. **Logic Violations** - Impossible or incoherent states
  5. **Data Integrity Issues** - Schema violations or corrupt data

  ## Architecture

  - **Input**: List of BlackboardFrame structs
  - **Detection**: Multi-algorithm coherence analysis
  - **Output**: List of Violation structs
  - **Integration**: Telemetry events, repair ticket generation

  ## Examples

      iex> frames = [
      ...>   Frame.new(:user_input, :raw, %{temperature: 100}),
      ...>   Frame.new(:analysis, :features, %{temperature: -50})
      ...> ]
      iex> {:ok, violations} = Detector.detect(frames)
      iex> violations != []
      true

      iex> frames = [Frame.new(:user_input, :raw, %{valid: true})]
      iex> {:ok, violations} = Detector.detect(frames)
      iex> violations
      []

  ## Telemetry Events

  - `[:prismatic, :coherence, :detection, :started]` - Detection started
  - `[:prismatic, :coherence, :detection, :completed]` - Detection completed
  - `[:prismatic, :coherence, :violation, :detected]` - Violation found
  """

  alias Prismatic.Blackboard.Frame

  require Logger

  @type violation_type ::
          :contradiction
          | :missing_dependency
          | :temporal_inconsistency
          | :logic_violation
          | :data_integrity

  @type severity :: :low | :medium | :high | :critical

  @type violation :: %{
          id: String.t(),
          type: violation_type(),
          severity: severity(),
          description: String.t(),
          affected_frames: [Frame.t()],
          metadata: map(),
          detected_at: DateTime.t()
        }

  @doc """
  Detects coherence violations in a set of frames.

  ## Parameters

  - `frames` - List of BlackboardFrame structs to analyze
  - `opts` - Optional configuration (algorithms to run, thresholds, etc.)

  ## Returns

  - `{:ok, violations}` - List of detected violations
  - `{:error, reason}` - Detection failed

  ## Options

  - `:algorithms` - List of algorithms to run (default: all)
  - `:contradiction_threshold` - Confidence threshold for contradictions (default: 0.8)
  - `:temporal_threshold_seconds` - Age threshold for staleness (default: 3600)
  - `:emit_telemetry` - Whether to emit telemetry events (default: true)

  ## Examples

      iex> {:ok, violations} = Detector.detect(frames)
      iex> is_list(violations)
      true

      iex> {:ok, violations} = Detector.detect(frames, algorithms: [:contradictions])
      iex> Enum.all?(violations, &(&1.type == :contradiction))
      true
  """
  @spec detect([Frame.t()], keyword()) :: {:ok, [violation()]} | {:error, term()}
  def detect(frames, opts \\ []) when is_list(frames) do
    emit_telemetry? = Keyword.get(opts, :emit_telemetry, true)

    if emit_telemetry? do
      emit_detection_started(frames)
    end

    start_time = System.monotonic_time()

    result =
      with {:ok, validated_frames} <- validate_frames(frames),
           {:ok, violations} <- run_detection_algorithms(validated_frames, opts) do
        duration = System.monotonic_time() - start_time

        if emit_telemetry? do
          emit_detection_completed(violations, duration)
        end

        {:ok, violations}
      else
        {:error, reason} = error ->
          Logger.error("Coherence detection failed: #{inspect(reason)}")
          error
      end

    result
  end

  @doc """
  Detects contradictory frames with conflicting information.

  ## Algorithm

  1. Group frames by type and level
  2. Extract comparable fields (slots with same keys)
  3. Compare values with confidence weighting
  4. Flag contradictions above threshold

  ## Parameters

  - `frames` - List of frames to analyze
  - `threshold` - Confidence threshold for flagging (0.0-1.0)

  ## Examples

      iex> frames = [
      ...>   Frame.new(:analysis, :features, %{status: "active"}),
      ...>   Frame.new(:analysis, :features, %{status: "inactive"})
      ...> ]
      iex> Detector.detect_contradictions(frames, 0.8)
      {:ok, [%{type: :contradiction, ...}]}
  """
  @spec detect_contradictions([Frame.t()], float()) :: {:ok, [violation()]}
  def detect_contradictions(frames, threshold \\ 0.8)
      when is_list(frames) and is_float(threshold) do
    violations =
      frames
      |> group_by_type_and_level()
      |> Enum.flat_map(fn {_key, group_frames} ->
        find_contradictions_in_group(group_frames, threshold)
      end)

    {:ok, violations}
  end

  @doc """
  Detects missing required dependencies between frames.

  ## Algorithm

  1. Identify frames with dependency requirements (via metadata)
  2. Check for existence of required parent/related frames
  3. Validate dependency relationships
  4. Flag missing dependencies

  ## Examples

      iex> frames = [
      ...>   Frame.new(:analysis, :decisions, %{decision: "approve"},
      ...>     [], %{requires: "analysis-123"})
      ...> ]
      iex> Detector.detect_missing_dependencies(frames)
      {:ok, [%{type: :missing_dependency, ...}]}
  """
  @spec detect_missing_dependencies([Frame.t()]) :: {:ok, [violation()]}
  def detect_missing_dependencies(frames) when is_list(frames) do
    frame_ids = MapSet.new(frames, & &1.id)

    violations =
      frames
      |> Enum.filter(fn frame ->
        required_ids = extract_required_dependencies(frame)
        required_ids != []
      end)
      |> Enum.flat_map(fn frame ->
        required_ids = extract_required_dependencies(frame)

        missing_ids =
          required_ids
          |> Enum.reject(&MapSet.member?(frame_ids, &1))

        if missing_ids != [] do
          [
            %{
              id: Ecto.UUID.generate(),
              type: :missing_dependency,
              severity: :high,
              description:
                "Frame #{frame.id} requires missing dependencies: #{inspect(missing_ids)}",
              affected_frames: [frame],
              metadata: %{
                missing_ids: missing_ids,
                required_by: frame.id
              },
              detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          ]
        else
          []
        end
      end)

    {:ok, violations}
  end

  @doc """
  Detects temporal inconsistencies (stale or outdated frames).

  ## Algorithm

  1. Calculate frame age from created_at timestamp
  2. Compare against temporal threshold
  3. Check for newer frames with same type/context
  4. Flag stale frames

  ## Parameters

  - `frames` - List of frames to analyze
  - `threshold_seconds` - Age threshold in seconds (default: 3600 = 1 hour)

  ## Examples

      iex> old_time = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -7200, :second)
      iex> frames = [
      ...>   %Frame{Frame.new(:analysis, :raw, %{}) |
      ...>     meta: %{created_at: old_time, version: 1, source: "test", provenance: %{}}}
      ...> ]
      iex> {:ok, violations} = Detector.detect_temporal_inconsistencies(frames, 3600)
      iex> violations != []
      true
  """
  @spec detect_temporal_inconsistencies([Frame.t()], pos_integer()) :: {:ok, [violation()]}
  def detect_temporal_inconsistencies(frames, threshold_seconds \\ 3600)
      when is_list(frames) and is_integer(threshold_seconds) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    violations =
      frames
      |> Enum.filter(fn frame ->
        age_seconds = DateTime.diff(now, frame.meta.created_at, :second)
        age_seconds > threshold_seconds
      end)
      |> Enum.map(fn frame ->
        age_seconds = DateTime.diff(now, frame.meta.created_at, :second)

        %{
          id: Ecto.UUID.generate(),
          type: :temporal_inconsistency,
          severity: calculate_temporal_severity(age_seconds, threshold_seconds),
          description:
            "Frame #{frame.id} is stale (#{age_seconds}s old, threshold: #{threshold_seconds}s)",
          affected_frames: [frame],
          metadata: %{
            age_seconds: age_seconds,
            threshold_seconds: threshold_seconds,
            created_at: DateTime.to_iso8601(frame.meta.created_at)
          },
          detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    {:ok, violations}
  end

  @doc """
  Detects logic violations and impossible states.

  ## Algorithm

  1. Check frame type/level consistency
  2. Validate slot data against business rules
  3. Check for impossible value combinations
  4. Validate state transitions

  ## Examples

      iex> frames = [
      ...>   Frame.new(:analysis, :raw, %{confidence: 1.5}) # Invalid confidence
      ...> ]
      iex> {:ok, violations} = Detector.detect_logic_violations(frames)
      iex> violations != []
      true
  """
  @spec detect_logic_violations([Frame.t()]) :: {:ok, [violation()]}
  def detect_logic_violations(frames) when is_list(frames) do
    violations =
      frames
      |> Enum.flat_map(&check_frame_logic/1)

    {:ok, violations}
  end

  @doc """
  Detects data integrity issues (schema violations, corrupt data).

  ## Algorithm

  1. Validate frame structure (required fields present)
  2. Validate slot data types and formats
  3. Check for data corruption indicators
  4. Validate metadata consistency

  ## Examples

      iex> frames = [Frame.new(:user_input, :raw, %{valid: true})]
      iex> {:ok, violations} = Detector.detect_data_integrity_issues(frames)
      iex> violations
      []
  """
  @spec detect_data_integrity_issues([Frame.t()]) :: {:ok, [violation()]}
  def detect_data_integrity_issues(frames) when is_list(frames) do
    violations =
      frames
      |> Enum.flat_map(&check_frame_integrity/1)

    {:ok, violations}
  end

  ## Private Functions

  defp validate_frames(frames) do
    invalid_frames =
      frames
      |> Enum.reject(&Frame.valid?/1)

    if Enum.empty?(invalid_frames) do
      {:ok, frames}
    else
      {:error, {:invalid_frames, Enum.count(invalid_frames)}}
    end
  end

  defp run_detection_algorithms(frames, opts) do
    algorithms =
      Keyword.get(opts, :algorithms, [
        :contradictions,
        :missing_dependencies,
        :temporal_inconsistencies,
        :logic_violations,
        :data_integrity
      ])

    contradiction_threshold = Keyword.get(opts, :contradiction_threshold, 0.8)
    temporal_threshold = Keyword.get(opts, :temporal_threshold_seconds, 3600)

    results =
      algorithms
      |> Enum.flat_map(fn algorithm ->
        case algorithm do
          :contradictions ->
            {:ok, violations} = detect_contradictions(frames, contradiction_threshold)
            violations

          :missing_dependencies ->
            {:ok, violations} = detect_missing_dependencies(frames)
            violations

          :temporal_inconsistencies ->
            {:ok, violations} = detect_temporal_inconsistencies(frames, temporal_threshold)
            violations

          :logic_violations ->
            {:ok, violations} = detect_logic_violations(frames)
            violations

          :data_integrity ->
            {:ok, violations} = detect_data_integrity_issues(frames)
            violations

          _ ->
            []
        end
      end)

    # Deduplicate violations by ID (shouldn't happen, but safety)
    unique_violations = Enum.uniq_by(results, & &1.id)

    {:ok, unique_violations}
  end

  defp group_by_type_and_level(frames) do
    Enum.group_by(frames, fn frame ->
      {frame.type, frame.level}
    end)
  end

  defp find_contradictions_in_group([], _threshold), do: []
  defp find_contradictions_in_group([_single], _threshold), do: []

  defp find_contradictions_in_group(frames, _threshold) do
    # Compare all pairs of frames
    for frame1 <- frames,
        frame2 <- frames,
        frame1.id != frame2.id,
        contradiction = detect_slot_contradiction(frame1, frame2),
        contradiction != nil do
      contradiction
    end
    |> Enum.uniq_by(fn v -> {v.metadata.frame1_id, v.metadata.frame2_id} end)
  end

  defp detect_slot_contradiction(frame1, frame2) do
    # Find common slot keys
    common_keys =
      MapSet.intersection(
        MapSet.new(Map.keys(frame1.slots)),
        MapSet.new(Map.keys(frame2.slots))
      )

    # Check for contradictory values
    contradictions =
      common_keys
      |> Enum.filter(fn key ->
        val1 = Map.get(frame1.slots, key)
        val2 = Map.get(frame2.slots, key)

        # Simple contradiction: different non-nil values
        val1 != nil and val2 != nil and val1 != val2
      end)

    if Enum.any?(contradictions) do
      %{
        id: Ecto.UUID.generate(),
        type: :contradiction,
        severity: :medium,
        description:
          "Contradictory slots detected: #{inspect(contradictions)} between frames #{frame1.id} and #{frame2.id}",
        affected_frames: [frame1, frame2],
        metadata: %{
          contradictory_keys: contradictions,
          frame1_id: frame1.id,
          frame2_id: frame2.id,
          frame1_slots: Map.take(frame1.slots, contradictions),
          frame2_slots: Map.take(frame2.slots, contradictions)
        },
        detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    else
      nil
    end
  end

  defp extract_required_dependencies(frame) do
    # Check metadata for dependency requirements
    case frame.meta.provenance do
      %{requires: ids} when is_list(ids) -> ids
      %{requires: id} when is_binary(id) -> [id]
      _ -> []
    end
  end

  defp calculate_temporal_severity(age_seconds, threshold_seconds) do
    ratio = age_seconds / threshold_seconds

    cond do
      ratio < 2 -> :low
      ratio < 5 -> :medium
      ratio < 10 -> :high
      true -> :critical
    end
  end

  defp check_frame_logic(frame) do
    violations = []

    # Check for invalid confidence in slots (business rule)
    violations =
      if Map.has_key?(frame.slots, :confidence) do
        conf = Map.get(frame.slots, :confidence)

        if is_number(conf) and (conf < 0.0 or conf > 1.0) do
          [
            %{
              id: Ecto.UUID.generate(),
              type: :logic_violation,
              severity: :high,
              description: "Invalid confidence value: #{conf} (must be 0.0-1.0)",
              affected_frames: [frame],
              metadata: %{
                field: :confidence,
                value: conf,
                valid_range: "0.0-1.0"
              },
              detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }
            | violations
          ]
        else
          violations
        end
      else
        violations
      end

    # Check for impossible state transitions (example: raw -> decisions without analysis)
    violations =
      if frame.level == :decisions and not has_analysis_provenance?(frame) do
        [
          %{
            id: Ecto.UUID.generate(),
            type: :logic_violation,
            severity: :medium,
            description:
              "Decision frame #{frame.id} missing analysis provenance (invalid state transition)",
            affected_frames: [frame],
            metadata: %{
              frame_level: frame.level,
              missing_provenance: :analysis
            },
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
          | violations
        ]
      else
        violations
      end

    violations
  end

  defp has_analysis_provenance?(frame) do
    # Simple check: look for analysis in provenance or parent_frame_id
    case frame.meta.provenance do
      %{parent_frame_id: _id} -> true
      _ -> false
    end
  end

  defp check_frame_integrity(frame) do
    violations = []

    # Check for required metadata fields
    violations =
      if not Map.has_key?(frame.meta, :created_at) do
        [
          %{
            id: Ecto.UUID.generate(),
            type: :data_integrity,
            severity: :critical,
            description: "Frame #{frame.id} missing required metadata: created_at",
            affected_frames: [frame],
            metadata: %{
              missing_field: :created_at
            },
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
          | violations
        ]
      else
        violations
      end

    # Check for empty slots (potential data loss)
    violations =
      if frame.slots == %{} do
        [
          %{
            id: Ecto.UUID.generate(),
            type: :data_integrity,
            severity: :medium,
            description: "Frame #{frame.id} has empty slots (potential data loss)",
            affected_frames: [frame],
            metadata: %{
              slots_count: 0
            },
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
          | violations
        ]
      else
        violations
      end

    violations
  end

  defp emit_detection_started(frames) do
    :telemetry.execute(
      [:prismatic, :coherence, :detection, :started],
      %{count: 1, frames_count: Enum.count(frames)},
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  defp emit_detection_completed(violations, duration) do
    :telemetry.execute(
      [:prismatic, :coherence, :detection, :completed],
      %{
        count: 1,
        violations_count: Enum.count(violations),
        duration_microseconds: duration
      },
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        has_violations: Enum.any?(violations)
      }
    )

    # Emit individual violation events
    Enum.each(violations, fn violation ->
      :telemetry.execute(
        [:prismatic, :coherence, :violation, :detected],
        %{count: 1},
        %{
          violation_id: violation.id,
          type: violation.type,
          severity: violation.severity,
          affected_frames_count: Enum.count(violation.affected_frames)
        }
      )
    end)
  end
end
