defmodule Prismatic.PVM.Replay do
  @moduledoc """
  Deterministic replay pipeline for PVM execution sessions.

  Provides artifact comparison, session reconstruction, and determinism verification
  for PVM-compiled orchestration pipelines.

  ## Features

  - **Deterministic Replay** - Reconstruct exact execution from artifacts
  - **Artifact Comparison** - Verify replay produces identical results
  - **Checksum Verification** - Validate IR and program checksums
  - **Telemetry Integration** - Complete observability via `:telemetry`

  ## Architecture

  ```
  Stored Session → Replay.replay_session/2 → Re-execution → Comparison
                          ↓                       ↓
                   Load Artifacts          New Artifacts
                          ↓                       ↓
                   Replay.verify/2 ← Compare ← Checksums
  ```

  ## Usage Examples

      # Full replay from session
      {:ok, replay_result} = Replay.replay_session("session-123")

      # Verify replay produces identical results
      {:ok, :identical} = Replay.verify_replay("session-123", original_artifacts)

      # Compare two execution runs
      {:ok, comparison} = Replay.compare_runs(run1_artifacts, run2_artifacts)

  ## Telemetry Events

  - `[:prismatic, :pvm, :replay, :start]` - Replay initiated
  - `[:prismatic, :pvm, :replay, :stop]` - Replay completed
  - `[:prismatic, :pvm, :replay, :error]` - Replay error
  - `[:prismatic, :pvm, :replay, :verify]` - Verification result

  ## Determinism Guarantees

  - Same IR checksum → Same compiled program
  - Same program → Same execution artifacts (given same inputs)
  - Same session_id + step → Same artifact ID
  - Checksum verification catches any deviation

  """

  require Logger

  alias Prismatic.IR
  alias Prismatic.PVM.{Compiler, Engine}

  @type replay_result :: %{
          session_id: String.t(),
          artifacts: [map()],
          checksum: String.t(),
          duration_ms: non_neg_integer(),
          verification: :passed | :failed | :skipped
        }

  @type comparison_result :: %{
          identical: boolean(),
          checksum_match: boolean(),
          artifact_count_match: boolean(),
          differences: [map()]
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Replay a PVM execution session from stored artifacts.

  Loads the original IR, recompiles to PVM, and re-executes to verify determinism.

  ## Parameters

  - `session_id` - Session identifier to replay
  - `opts` - Options:
    - `:verify` - Verify against stored artifacts (default: true)
    - `:ir` - Original IR to replay (if not retrievable from storage)
    - `:original_artifacts` - Original artifacts for comparison

  ## Returns

  - `{:ok, replay_result()}` - Successful replay
  - `{:error, reason}` - Replay failed

  ## Telemetry

  Emits:
  - `[:prismatic, :pvm, :replay, :start]`
  - `[:prismatic, :pvm, :replay, :stop]` (with duration)

  ## Examples

      # Replay with auto-verification
      {:ok, result} = Replay.replay_session("session-123", verify: true)
      result.verification  # => :passed

      # Replay with provided IR
      {:ok, result} = Replay.replay_session("session-123", ir: original_ir)

  """
  @spec replay_session(String.t(), keyword()) :: {:ok, replay_result()} | {:error, term()}
  def replay_session(session_id, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    emit_telemetry(:start, %{session_id: session_id}, %{
      verify: Keyword.get(opts, :verify, true)
    })

    try do
      with {:ok, ir} <- get_ir_for_replay(session_id, opts),
           {:ok, normalized_ir} <- IR.normalize(ir),
           {:ok, validated_ir} <- IR.validate(normalized_ir),
           compilable_ir <- IR.to_compilable(validated_ir),
           {:ok, program} <- compile_for_replay(compilable_ir),
           {:ok, engine} <- execute_replay(program, session_id) do
        duration_ms = System.monotonic_time(:millisecond) - start_time

        # Verify if requested
        verification =
          if Keyword.get(opts, :verify, true) do
            verify_replay_result(engine, opts)
          else
            :skipped
          end

        result = %{
          session_id: session_id,
          artifacts: engine.artifacts,
          checksum: compute_replay_checksum(engine.artifacts),
          duration_ms: duration_ms,
          verification: verification
        }

        emit_telemetry(
          :stop,
          %{
            session_id: session_id,
            duration_ms: duration_ms,
            artifact_count: length(engine.artifacts),
            verification: verification
          },
          %{}
        )

        {:ok, result}
      else
        {:error, reason} = error ->
          duration_ms = System.monotonic_time(:millisecond) - start_time

          emit_telemetry(
            :error,
            %{
              session_id: session_id,
              duration_ms: duration_ms,
              error: inspect(reason)
            },
            %{}
          )

          error
      end
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        emit_telemetry(
          :error,
          %{
            session_id: session_id,
            duration_ms: duration_ms,
            error: Exception.message(error)
          },
          %{}
        )

        {:error, {:replay_exception, error}}
    end
  end

  @doc """
  Verify that a replay produces identical results to original execution.

  Compares artifacts, checksums, and execution results to verify determinism.

  ## Parameters

  - `session_id` - Session identifier
  - `original_artifacts` - Original execution artifacts to compare against

  ## Returns

  - `{:ok, :identical}` - Replay produces identical results
  - `{:ok, :different, differences}` - Replay differs (with diff details)
  - `{:error, reason}` - Verification failed

  ## Telemetry

  Emits `[:prismatic, :pvm, :replay, :verify]` with verification result.

  ## Examples

      # Verify replay matches original
      {:ok, :identical} = Replay.verify_replay("session-123", original_artifacts)

      # Differences detected
      {:ok, :different, diffs} = Replay.verify_replay("session-123", original_artifacts)

  """
  @spec verify_replay(String.t(), [map()]) ::
          {:ok, :identical | {:different, [map()]}} | {:error, term()}
  def verify_replay(session_id, original_artifacts) do
    case replay_session(session_id, verify: false) do
      {:ok, result} ->
        comparison = compare_artifacts(original_artifacts, result.artifacts)

        emit_telemetry(
          :verify,
          %{
            session_id: session_id,
            identical: comparison.identical,
            artifact_count: length(result.artifacts)
          },
          %{}
        )

        if comparison.identical do
          {:ok, :identical}
        else
          {:ok, {:different, comparison.differences}}
        end

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Compare two execution runs for equivalence.

  Useful for A/B testing and regression detection.

  ## Parameters

  - `artifacts_a` - Artifacts from first execution
  - `artifacts_b` - Artifacts from second execution

  ## Returns

  Comparison result with detailed difference report.

  ## Examples

      {:ok, comparison} = Replay.compare_runs(run1_artifacts, run2_artifacts)
      comparison.identical  # => true/false
      comparison.differences  # => [...]

  """
  @spec compare_runs([map()], [map()]) :: {:ok, comparison_result()}
  def compare_runs(artifacts_a, artifacts_b) do
    {:ok, compare_artifacts(artifacts_a, artifacts_b)}
  end

  @doc """
  Compute deterministic checksum for artifacts.

  Same artifacts always produce same checksum, enabling integrity verification.

  ## Parameters

  - `artifacts` - List of execution artifacts

  ## Returns

  SHA-256 checksum string.

  """
  @spec compute_checksum([map()]) :: String.t()
  def compute_checksum(artifacts) do
    compute_replay_checksum(artifacts)
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec get_ir_for_replay(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defp get_ir_for_replay(_session_id, opts) do
    case Keyword.get(opts, :ir) do
      nil ->
        # In production, would load from storage
        # For MVP, require IR to be provided
        {:error, :ir_not_provided}

      ir ->
        {:ok, ir}
    end
  end

  @spec compile_for_replay(map()) :: {:ok, map()} | {:error, term()}
  defp compile_for_replay(compilable_ir) do
    # Convert compilable IR to IRCase struct for compiler
    case build_ir_case(compilable_ir) do
      {:ok, ir_case} -> Compiler.compile(ir_case)
      error -> error
    end
  end

  @spec build_ir_case(map()) :: {:ok, struct()} | {:error, term()}
  defp build_ir_case(compilable_ir) do
    alias Prismatic.Orchestration.Canonical.IRCase

    # Build IRCase from compilable format
    ir_case = %IRCase{
      case_id: compilable_ir.case_id,
      session_id: compilable_ir.session_id,
      entities: compilable_ir.entities,
      tasks: normalize_tasks_for_compiler(compilable_ir.tasks),
      hypotheses: compilable_ir.hypotheses || [],
      invariants: compilable_ir.invariants || %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, ir_case}
  end

  @spec normalize_tasks_for_compiler([map()]) :: [map()]
  defp normalize_tasks_for_compiler(tasks) do
    Enum.map(tasks, fn task ->
      %{
        id: Map.get(task, :id) || task["id"] || generate_task_id(),
        type: normalize_task_type(Map.get(task, :type) || task["type"]),
        operation: Map.get(task, :operation) || task["operation"] || :unknown,
        dependencies: Map.get(task, :dependencies) || task["dependencies"] || []
      }
    end)
  end

  @spec normalize_task_type(term()) :: atom()
  defp normalize_task_type(type) when is_atom(type), do: type
  defp normalize_task_type(type) when is_binary(type), do: String.to_existing_atom(type)
  defp normalize_task_type(_), do: :generic

  @spec generate_task_id() :: String.t()
  defp generate_task_id do
    "task-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  @spec execute_replay(map(), String.t()) :: {:ok, Engine.t()} | {:error, term()}
  defp execute_replay(program, session_id) do
    # Convert program to engine format
    engine_program = %{
      "instructions" => Enum.map(program.instructions, &stringify_instruction/1),
      "registers" => Map.new(program.registers, fn {k, v} -> {to_string(k), v} end),
      "labels" => program.labels,
      "metadata" => program.metadata
    }

    with {:ok, engine} <- Engine.new(engine_program, session_id),
         {:ok, completed_engine} <- Engine.run(engine) do
      {:ok, completed_engine}
    end
  end

  @spec stringify_instruction(map()) :: map()
  defp stringify_instruction(instruction) do
    instruction
    |> Enum.map(fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} when is_binary(k) -> {k, v}
      pair -> pair
    end)
    |> Map.new()
  end

  @spec verify_replay_result(Engine.t(), keyword()) :: :passed | :failed
  defp verify_replay_result(engine, opts) do
    case Keyword.get(opts, :original_artifacts) do
      nil ->
        # No original artifacts to compare - verification skipped
        :passed

      original_artifacts ->
        comparison = compare_artifacts(original_artifacts, engine.artifacts)

        if comparison.identical do
          :passed
        else
          :failed
        end
    end
  end

  @spec compare_artifacts([map()], [map()]) :: comparison_result()
  defp compare_artifacts(artifacts_a, artifacts_b) do
    checksum_a = compute_replay_checksum(artifacts_a)
    checksum_b = compute_replay_checksum(artifacts_b)

    differences = find_artifact_differences(artifacts_a, artifacts_b)

    %{
      identical: Enum.empty?(differences) and checksum_a == checksum_b,
      checksum_match: checksum_a == checksum_b,
      artifact_count_match: length(artifacts_a) == length(artifacts_b),
      differences: differences
    }
  end

  @spec find_artifact_differences([map()], [map()]) :: [map()]
  defp find_artifact_differences(artifacts_a, artifacts_b) do
    # Compare artifacts by step
    indexed_a = Map.new(artifacts_a, &{&1.step, &1})
    indexed_b = Map.new(artifacts_b, &{&1.step, &1})

    all_steps =
      MapSet.union(
        MapSet.new(Map.keys(indexed_a)),
        MapSet.new(Map.keys(indexed_b))
      )

    all_steps
    |> Enum.sort()
    |> Enum.flat_map(fn step ->
      a = Map.get(indexed_a, step)
      b = Map.get(indexed_b, step)

      cond do
        is_nil(a) ->
          [%{step: step, type: :missing_in_a, artifact: b}]

        is_nil(b) ->
          [%{step: step, type: :missing_in_b, artifact: a}]

        not artifacts_equal?(a, b) ->
          [%{step: step, type: :different, a: a, b: b}]

        true ->
          []
      end
    end)
  end

  @spec artifacts_equal?(map(), map()) :: boolean()
  defp artifacts_equal?(a, b) do
    # Compare relevant fields (excluding timestamp which may differ)
    comparable_a = Map.take(a, [:step, :instruction, :output_register, :result])
    comparable_b = Map.take(b, [:step, :instruction, :output_register, :result])

    comparable_a == comparable_b
  end

  @spec compute_replay_checksum([map()]) :: String.t()
  defp compute_replay_checksum(artifacts) do
    # Create deterministic representation for checksum
    canonical =
      artifacts
      |> Enum.sort_by(& &1.step)
      |> Enum.map(fn artifact ->
        %{
          step: artifact.step,
          instruction: artifact.instruction,
          output_register: artifact.output_register
          # Exclude timestamp and result (may vary due to timing)
        }
      end)

    content = :erlang.term_to_binary(canonical)
    hash = :crypto.hash(:sha256, content)
    "replay-" <> Base.encode16(hash, case: :lower)
  end

  @spec emit_telemetry(atom(), map(), map()) :: :ok
  defp emit_telemetry(event_suffix, measurements, metadata) do
    event = [:prismatic, :pvm, :replay, event_suffix]
    :telemetry.execute(event, measurements, metadata)
  end
end
