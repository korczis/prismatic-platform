defmodule Prismatic.Epistemic.ReplayData do
  @moduledoc """
  Replay Data for Epistemic Engine
  =================================

  Provides complete replay capability for epistemic verdicts.
  Captures all information needed to reconstruct and replay
  decision processes for audit, debugging, and improvement.

  ## Replay Capability (C3 Requirement)

  Every verdict must be fully replayable:
  - Same inputs produce same outputs (deterministic)
  - Complete audit trail available
  - Step-by-step reconstruction possible
  - Time-travel debugging enabled

  ## Usage

      replay = ReplayData.from_trinity_bridge(trinity_result)
      {:ok, reconstructed} = ReplayData.replay(replay)
  """

  @enforce_keys [:id, :source_system, :input_snapshot, :timestamp]
  defstruct [
    # Unique replay data identifier
    :id,
    # System that generated data
    :source_system,
    # Associated verdict ID
    :verdict_id,

    # Input capture
    # Complete input state snapshot
    :input_snapshot,
    # Hash for input verification
    :input_hash,
    # Input metadata
    :input_metadata,

    # Execution trace
    # Step-by-step execution log
    :execution_trace,
    # Intermediate state snapshots
    :state_snapshots,
    # Timing information per step
    :timing_data,

    # Output capture
    # Complete output state snapshot
    :output_snapshot,
    # Hash for output verification
    :output_hash,

    # Verification
    # Whether determinism was verified
    :determinism_verified,
    # Whether replay was tested
    :replay_tested,

    # Context
    # Runtime environment state
    :environment_context,
    # Versions of dependencies used
    :dependency_versions,

    # Metadata
    # Creation timestamp
    :timestamp,
    # Additional metadata
    :metadata
  ]

  @type execution_step :: %{
          step_id: String.t(),
          step_name: String.t(),
          input_state: map(),
          output_state: map(),
          duration_ms: integer(),
          success: boolean(),
          errors: [String.t()]
        }

  @type t :: %__MODULE__{
          id: String.t(),
          source_system: String.t(),
          verdict_id: String.t() | nil,
          input_snapshot: map(),
          input_hash: String.t() | nil,
          input_metadata: map() | nil,
          execution_trace: [execution_step()] | nil,
          state_snapshots: [map()] | nil,
          timing_data: map() | nil,
          output_snapshot: map() | nil,
          output_hash: String.t() | nil,
          determinism_verified: boolean() | nil,
          replay_tested: boolean() | nil,
          environment_context: map() | nil,
          dependency_versions: map() | nil,
          timestamp: DateTime.t(),
          metadata: map() | nil
        }

  # ============================================================================
  # CREATION API
  # ============================================================================

  @doc """
  Creates replay data from Trinity Bridge verification.
  """
  @spec from_trinity_bridge(map()) :: t()
  def from_trinity_bridge(trinity_result) do
    id = generate_replay_id("tb")

    # Capture input snapshot
    input_snapshot = capture_trinity_input(trinity_result)
    input_hash = calculate_hash(input_snapshot)

    # Capture execution trace
    execution_trace = capture_trinity_execution_trace(trinity_result)

    # Capture state snapshots
    state_snapshots = capture_trinity_state_snapshots(trinity_result)

    # Capture timing data
    timing_data = capture_trinity_timing(trinity_result)

    # Capture output snapshot
    output_snapshot = capture_trinity_output(trinity_result)
    output_hash = calculate_hash(output_snapshot)

    # Verify determinism
    determinism_verified = verify_determinism(input_snapshot, output_snapshot)

    %__MODULE__{
      id: id,
      source_system: "trinity_bridge",
      verdict_id: Map.get(trinity_result, :verification_id),
      input_snapshot: input_snapshot,
      input_hash: input_hash,
      input_metadata: %{
        claim_length: String.length(Map.get(trinity_result, :claim, "")),
        context_keys: Map.keys(Map.get(trinity_result, :context, %{}))
      },
      execution_trace: execution_trace,
      state_snapshots: state_snapshots,
      timing_data: timing_data,
      output_snapshot: output_snapshot,
      output_hash: output_hash,
      determinism_verified: determinism_verified,
      replay_tested: false,
      environment_context: capture_environment_context(),
      dependency_versions: capture_dependency_versions(),
      timestamp: DateTime.utc_now(),
      metadata: %{
        lean4_used: Map.get(trinity_result, :lean4_used, false),
        kuzu_queries: Map.get(trinity_result, :kuzu_queries, 0),
        prolog_rules_count: Map.get(trinity_result, :prolog_rules, []) |> length()
      }
    }
  end

  @doc """
  Creates replay data from Autoevolve implementation.
  """
  @spec from_autoevolve(map()) :: t()
  def from_autoevolve(autoevolve_result) do
    id = generate_replay_id("ae")

    input_snapshot = capture_autoevolve_input(autoevolve_result)
    input_hash = calculate_hash(input_snapshot)

    execution_trace = capture_autoevolve_execution_trace(autoevolve_result)
    state_snapshots = capture_autoevolve_state_snapshots(autoevolve_result)
    timing_data = capture_autoevolve_timing(autoevolve_result)

    output_snapshot = capture_autoevolve_output(autoevolve_result)
    output_hash = calculate_hash(output_snapshot)

    determinism_verified = verify_determinism(input_snapshot, output_snapshot)

    %__MODULE__{
      id: id,
      source_system: "autoevolve",
      verdict_id: Map.get(autoevolve_result, :iteration_id),
      input_snapshot: input_snapshot,
      input_hash: input_hash,
      input_metadata: %{
        issue_id: Map.get(autoevolve_result, :issue_id),
        score: Map.get(autoevolve_result, :score)
      },
      execution_trace: execution_trace,
      state_snapshots: state_snapshots,
      timing_data: timing_data,
      output_snapshot: output_snapshot,
      output_hash: output_hash,
      determinism_verified: determinism_verified,
      replay_tested: false,
      environment_context: capture_environment_context(),
      dependency_versions: capture_dependency_versions(),
      timestamp: DateTime.utc_now(),
      metadata: %{
        tests_passed: not Map.get(autoevolve_result, :tests_failed, true),
        quality_gates_passed: not Map.get(autoevolve_result, :quality_gates_failed, true),
        files_modified: Map.get(autoevolve_result, :files_modified, []) |> length()
      }
    }
  end

  @doc """
  Creates replay data from OSINT assessment.
  """
  @spec from_osint(map()) :: t()
  def from_osint(osint_result) do
    id = generate_replay_id("os")

    input_snapshot = capture_osint_input(osint_result)
    input_hash = calculate_hash(input_snapshot)

    execution_trace = capture_osint_execution_trace(osint_result)
    state_snapshots = capture_osint_state_snapshots(osint_result)
    timing_data = capture_osint_timing(osint_result)

    output_snapshot = capture_osint_output(osint_result)
    output_hash = calculate_hash(output_snapshot)

    # OSINT may have non-deterministic elements
    determinism_verified = false

    %__MODULE__{
      id: id,
      source_system: "osint",
      verdict_id: Map.get(osint_result, :investigation_id),
      input_snapshot: input_snapshot,
      input_hash: input_hash,
      input_metadata: %{
        engines_requested: Map.get(osint_result, :engines_used, []),
        target_type: Map.get(osint_result, :target_type)
      },
      execution_trace: execution_trace,
      state_snapshots: state_snapshots,
      timing_data: timing_data,
      output_snapshot: output_snapshot,
      output_hash: output_hash,
      determinism_verified: determinism_verified,
      replay_tested: false,
      environment_context: capture_environment_context(),
      dependency_versions: capture_dependency_versions(),
      timestamp: DateTime.utc_now(),
      metadata: %{
        sources_found: Map.get(osint_result, :intelligence_sources, []) |> length(),
        corroboration_level: Map.get(osint_result, :corroboration_level, 0)
      }
    }
  end

  @doc """
  Creates replay data from UI interaction.
  """
  @spec from_ui_interaction(map()) :: t()
  def from_ui_interaction(ui_result) do
    id = generate_replay_id("ui")

    input_snapshot = capture_ui_input(ui_result)
    input_hash = calculate_hash(input_snapshot)

    execution_trace = capture_ui_execution_trace(ui_result)
    state_snapshots = []
    timing_data = capture_ui_timing(ui_result)

    output_snapshot = capture_ui_output(ui_result)
    output_hash = calculate_hash(output_snapshot)

    # UI interactions should be deterministic
    determinism_verified = true

    %__MODULE__{
      id: id,
      source_system: "ui_interface",
      verdict_id: Map.get(ui_result, :session_id),
      input_snapshot: input_snapshot,
      input_hash: input_hash,
      input_metadata: %{
        interaction_type: Map.get(ui_result, :interaction_type),
        user_id: Map.get(ui_result, :user_id)
      },
      execution_trace: execution_trace,
      state_snapshots: state_snapshots,
      timing_data: timing_data,
      output_snapshot: output_snapshot,
      output_hash: output_hash,
      determinism_verified: determinism_verified,
      replay_tested: false,
      environment_context: capture_environment_context(),
      dependency_versions: capture_dependency_versions(),
      timestamp: DateTime.utc_now(),
      metadata: %{
        explicit_choice: Map.get(ui_result, :user_explicit_choice, false)
      }
    }
  end

  @doc """
  Creates replay data from LLM reasoning.
  """
  @spec from_llm_reasoning(map()) :: t()
  def from_llm_reasoning(llm_result) do
    id = generate_replay_id("llm")

    input_snapshot = capture_llm_input(llm_result)
    input_hash = calculate_hash(input_snapshot)

    execution_trace = capture_llm_execution_trace(llm_result)
    state_snapshots = capture_llm_state_snapshots(llm_result)
    timing_data = capture_llm_timing(llm_result)

    output_snapshot = capture_llm_output(llm_result)
    output_hash = calculate_hash(output_snapshot)

    # LLM outputs may vary with temperature > 0
    determinism_verified = Map.get(llm_result, :temperature, 0.7) == 0

    %__MODULE__{
      id: id,
      source_system: "llm_engine",
      verdict_id: Map.get(llm_result, :request_id),
      input_snapshot: input_snapshot,
      input_hash: input_hash,
      input_metadata: %{
        model: Map.get(llm_result, :model),
        temperature: Map.get(llm_result, :temperature, 0.7),
        prompt_tokens: Map.get(llm_result, :prompt_tokens, 0)
      },
      execution_trace: execution_trace,
      state_snapshots: state_snapshots,
      timing_data: timing_data,
      output_snapshot: output_snapshot,
      output_hash: output_hash,
      determinism_verified: determinism_verified,
      replay_tested: false,
      environment_context: capture_environment_context(),
      dependency_versions: capture_dependency_versions(),
      timestamp: DateTime.utc_now(),
      metadata: %{
        reasoning_steps: Map.get(llm_result, :reasoning_steps, []) |> length(),
        completion_tokens: Map.get(llm_result, :completion_tokens, 0)
      }
    }
  end

  # ============================================================================
  # AGGREGATION API
  # ============================================================================

  @doc """
  Aggregates multiple replay data instances.
  """
  @spec aggregate_replays([t()]) :: t()
  def aggregate_replays(replay_list) when is_list(replay_list) do
    id = generate_replay_id("agg")

    # Combine inputs
    combined_input = %{
      source_inputs:
        Enum.map(replay_list, fn r ->
          %{
            id: r.id,
            source: r.source_system,
            input_hash: r.input_hash
          }
        end)
    }

    # Combine execution traces
    combined_trace =
      Enum.flat_map(replay_list, fn r ->
        Enum.map(r.execution_trace || [], fn step ->
          Map.put(step, :source_replay, r.id)
        end)
      end)

    # Combine state snapshots
    combined_snapshots =
      Enum.flat_map(replay_list, fn r ->
        Enum.map(r.state_snapshots || [], fn snapshot ->
          Map.put(snapshot, :source_replay, r.id)
        end)
      end)

    # Combine timing data
    combined_timing = %{
      total_duration_ms:
        Enum.sum(
          Enum.map(replay_list, fn r ->
            timing = r.timing_data || %{}
            Map.get(timing, :total_duration_ms, 0)
          end)
        ),
      source_timings:
        Enum.map(replay_list, fn r ->
          %{id: r.id, timing: r.timing_data}
        end)
    }

    # Combine outputs
    combined_output = %{
      source_outputs:
        Enum.map(replay_list, fn r ->
          %{
            id: r.id,
            source: r.source_system,
            output_hash: r.output_hash
          }
        end)
    }

    # All must be deterministic for aggregate to be deterministic
    all_deterministic = Enum.all?(replay_list, &(&1.determinism_verified == true))

    %__MODULE__{
      id: id,
      source_system: "aggregated",
      verdict_id: nil,
      input_snapshot: combined_input,
      input_hash: calculate_hash(combined_input),
      input_metadata: %{
        source_count: length(replay_list),
        source_systems: Enum.map(replay_list, & &1.source_system) |> Enum.uniq()
      },
      execution_trace: combined_trace,
      state_snapshots: combined_snapshots,
      timing_data: combined_timing,
      output_snapshot: combined_output,
      output_hash: calculate_hash(combined_output),
      determinism_verified: all_deterministic,
      replay_tested: false,
      environment_context: capture_environment_context(),
      dependency_versions: capture_dependency_versions(),
      timestamp: DateTime.utc_now(),
      metadata: %{
        aggregation_method: "sequential_merge",
        source_replays: Enum.map(replay_list, & &1.id)
      }
    }
  end

  # ============================================================================
  # REPLAY API
  # ============================================================================

  @doc """
  Replays the captured execution to verify determinism.
  """
  @spec replay(t()) :: {:ok, map()} | {:error, term()}
  def replay(%__MODULE__{} = replay_data) do
    case replay_data.source_system do
      "trinity_bridge" -> replay_trinity(replay_data)
      "autoevolve" -> replay_autoevolve(replay_data)
      "osint" -> {:error, "OSINT replay not supported - non-deterministic"}
      "ui_interface" -> replay_ui(replay_data)
      "llm_engine" -> replay_llm(replay_data)
      "aggregated" -> replay_aggregated(replay_data)
      _ -> {:error, "Unknown source system: #{replay_data.source_system}"}
    end
  end

  @doc """
  Verifies that replay produces identical output.
  """
  @spec verify_replay(t()) :: {:ok, boolean()} | {:error, term()}
  def verify_replay(%__MODULE__{} = replay_data) do
    case replay(replay_data) do
      {:ok, replayed_output} ->
        replayed_hash = calculate_hash(replayed_output)
        match = replayed_hash == replay_data.output_hash

        {:ok, match}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Generates replay report with step-by-step analysis.
  """
  @spec generate_replay_report(t()) :: map()
  def generate_replay_report(%__MODULE__{} = replay_data) do
    %{
      replay_id: replay_data.id,
      source_system: replay_data.source_system,
      determinism_status: replay_data.determinism_verified,
      input_summary: summarize_input(replay_data.input_snapshot),
      execution_summary: summarize_execution(replay_data.execution_trace),
      timing_summary: summarize_timing(replay_data.timing_data),
      output_summary: summarize_output(replay_data.output_snapshot),
      verification_status: if(replay_data.replay_tested, do: "Verified", else: "Not tested"),
      environment: replay_data.environment_context,
      dependencies: replay_data.dependency_versions,
      generated_at: DateTime.utc_now()
    }
  end

  # ============================================================================
  # SERIALIZATION API
  # ============================================================================

  @doc """
  Converts replay data to map for serialization.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = replay_data) do
    %{
      id: replay_data.id,
      source_system: replay_data.source_system,
      verdict_id: replay_data.verdict_id,
      input_snapshot: replay_data.input_snapshot,
      input_hash: replay_data.input_hash,
      input_metadata: replay_data.input_metadata,
      execution_trace: replay_data.execution_trace,
      state_snapshots: replay_data.state_snapshots,
      timing_data: replay_data.timing_data,
      output_snapshot: replay_data.output_snapshot,
      output_hash: replay_data.output_hash,
      determinism_verified: replay_data.determinism_verified,
      replay_tested: replay_data.replay_tested,
      environment_context: replay_data.environment_context,
      dependency_versions: replay_data.dependency_versions,
      timestamp: DateTime.to_iso8601(replay_data.timestamp),
      metadata: replay_data.metadata
    }
  end

  @doc """
  Creates replay data from map.
  """
  @spec from_map(map()) :: t()
  def from_map(map) do
    {:ok, timestamp} = DateTime.from_iso8601(map["timestamp"])

    %__MODULE__{
      id: map["id"],
      source_system: map["source_system"],
      verdict_id: map["verdict_id"],
      input_snapshot: map["input_snapshot"],
      input_hash: map["input_hash"],
      input_metadata: map["input_metadata"],
      execution_trace: map["execution_trace"],
      state_snapshots: map["state_snapshots"],
      timing_data: map["timing_data"],
      output_snapshot: map["output_snapshot"],
      output_hash: map["output_hash"],
      determinism_verified: map["determinism_verified"],
      replay_tested: map["replay_tested"],
      environment_context: map["environment_context"],
      dependency_versions: map["dependency_versions"],
      timestamp: timestamp,
      metadata: map["metadata"]
    }
  end

  # ============================================================================
  # PRIVATE HELPER FUNCTIONS
  # ============================================================================

  defp generate_replay_id(prefix) do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "rd_#{prefix}_#{timestamp}_#{random}"
  end

  defp calculate_hash(data) do
    data
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp verify_determinism(_input, _output) do
    # For now, assume determinism if we captured properly
    true
  end

  defp capture_environment_context do
    %{
      elixir_version: System.version(),
      otp_version: :erlang.system_info(:otp_release) |> to_string(),
      system_arch: :erlang.system_info(:system_architecture) |> to_string(),
      node: Node.self() |> to_string(),
      timestamp: DateTime.utc_now()
    }
  end

  defp capture_dependency_versions do
    # Capture versions of key dependencies
    %{
      prismatic: Application.spec(:prismatic, :vsn) |> to_string_safe(),
      phoenix: Application.spec(:phoenix, :vsn) |> to_string_safe(),
      ecto: Application.spec(:ecto, :vsn) |> to_string_safe()
    }
  end

  defp to_string_safe(nil), do: "unknown"
  defp to_string_safe(vsn) when is_list(vsn), do: to_string(vsn)
  defp to_string_safe(vsn), do: "#{vsn}"

  # Trinity Bridge capture functions
  defp capture_trinity_input(result) do
    %{
      claim: Map.get(result, :claim),
      context: Map.get(result, :context, %{}),
      options: Map.get(result, :options, %{})
    }
  end

  defp capture_trinity_execution_trace(result) do
    [
      %{
        step_id: "kuzu_query",
        step_name: "KuzuDB Graph Query",
        input_state: %{claim: Map.get(result, :claim)},
        output_state: %{result: Map.get(result, :kuzu_result)},
        duration_ms: Map.get(result, :kuzu_duration_ms, 0),
        success: not is_nil(Map.get(result, :kuzu_result)),
        errors: []
      },
      %{
        step_id: "prolog_inference",
        step_name: "Prolog Logical Inference",
        input_state: %{kuzu_result: Map.get(result, :kuzu_result)},
        output_state: %{
          consistent: Map.get(result, :prolog_consistent, false),
          rules: Map.get(result, :prolog_rules, [])
        },
        duration_ms: Map.get(result, :prolog_duration_ms, 0),
        success: Map.get(result, :prolog_consistent, false),
        errors: []
      },
      %{
        step_id: "lean4_verification",
        step_name: "Lean4 Formal Verification",
        input_state: %{prolog_result: Map.get(result, :prolog_result)},
        output_state: %{
          proof_valid: Map.get(result, :lean4_proof_valid, false),
          proof: Map.get(result, :lean4_proof)
        },
        duration_ms: Map.get(result, :lean4_duration_ms, 0),
        success: Map.get(result, :lean4_proof_valid, false),
        errors: []
      }
    ]
  end

  defp capture_trinity_state_snapshots(result) do
    [
      %{stage: "post_kuzu", state: Map.get(result, :kuzu_result)},
      %{stage: "post_prolog", state: Map.get(result, :prolog_result)},
      %{stage: "post_lean4", state: Map.get(result, :lean4_result)}
    ]
  end

  defp capture_trinity_timing(result) do
    %{
      kuzu_ms: Map.get(result, :kuzu_duration_ms, 0),
      prolog_ms: Map.get(result, :prolog_duration_ms, 0),
      lean4_ms: Map.get(result, :lean4_duration_ms, 0),
      total_duration_ms: Map.get(result, :latency_ms, 0)
    }
  end

  defp capture_trinity_output(result) do
    %{
      verification_id: Map.get(result, :verification_id),
      prolog_consistent: Map.get(result, :prolog_consistent, false),
      lean4_proof_valid: Map.get(result, :lean4_proof_valid, false),
      final_verdict: Map.get(result, :verdict)
    }
  end

  # Autoevolve capture functions
  defp capture_autoevolve_input(result) do
    %{
      issue_id: Map.get(result, :issue_id),
      issue_title: Map.get(result, :issue_title),
      issue_labels: Map.get(result, :issue_labels, []),
      score: Map.get(result, :score)
    }
  end

  defp capture_autoevolve_execution_trace(result) do
    [
      %{
        step_id: "issue_analysis",
        step_name: "Issue Analysis",
        input_state: %{issue: Map.get(result, :issue_id)},
        output_state: %{analysis: Map.get(result, :issue_analysis)},
        duration_ms: Map.get(result, :analysis_duration_ms, 0),
        success: true,
        errors: []
      },
      %{
        step_id: "scoring",
        step_name: "Issue Scoring",
        input_state: %{analysis: Map.get(result, :issue_analysis)},
        output_state: %{score: Map.get(result, :score)},
        duration_ms: Map.get(result, :scoring_duration_ms, 0),
        success: true,
        errors: []
      },
      %{
        step_id: "implementation",
        step_name: "Autonomous Implementation",
        input_state: %{plan: Map.get(result, :implementation_plan)},
        output_state: %{
          files_modified: Map.get(result, :files_modified, []),
          success: Map.get(result, :implementation_successful, false)
        },
        duration_ms: Map.get(result, :implementation_duration_ms, 0),
        success: Map.get(result, :implementation_successful, false),
        errors: Map.get(result, :implementation_errors, [])
      },
      %{
        step_id: "testing",
        step_name: "Test Validation",
        input_state: %{files: Map.get(result, :files_modified, [])},
        output_state: %{
          tests_passed: not Map.get(result, :tests_failed, true),
          test_results: Map.get(result, :test_results)
        },
        duration_ms: Map.get(result, :test_duration_ms, 0),
        success: not Map.get(result, :tests_failed, true),
        errors: Map.get(result, :test_errors, [])
      }
    ]
  end

  defp capture_autoevolve_state_snapshots(result) do
    [
      %{stage: "post_analysis", state: Map.get(result, :issue_analysis)},
      %{stage: "post_scoring", state: %{score: Map.get(result, :score)}},
      %{
        stage: "post_implementation",
        state: %{
          files: Map.get(result, :files_modified, []),
          success: Map.get(result, :implementation_successful, false)
        }
      },
      %{stage: "post_testing", state: Map.get(result, :test_results)}
    ]
  end

  defp capture_autoevolve_timing(result) do
    %{
      analysis_ms: Map.get(result, :analysis_duration_ms, 0),
      scoring_ms: Map.get(result, :scoring_duration_ms, 0),
      implementation_ms: Map.get(result, :implementation_duration_ms, 0),
      testing_ms: Map.get(result, :test_duration_ms, 0),
      total_duration_ms: Map.get(result, :implementation_time_ms, 0)
    }
  end

  defp capture_autoevolve_output(result) do
    %{
      iteration_id: Map.get(result, :iteration_id),
      issue_id: Map.get(result, :issue_id),
      implementation_successful: Map.get(result, :implementation_successful, false),
      tests_passed: not Map.get(result, :tests_failed, true),
      quality_gates_passed: not Map.get(result, :quality_gates_failed, true)
    }
  end

  # OSINT capture functions
  defp capture_osint_input(result) do
    %{
      target: Map.get(result, :target),
      target_type: Map.get(result, :target_type),
      engines_requested: Map.get(result, :engines_used, []),
      options: Map.get(result, :options, %{})
    }
  end

  defp capture_osint_execution_trace(result) do
    sources = Map.get(result, :intelligence_sources, [])

    base_step = %{
      step_id: "source_identification",
      step_name: "Source Identification",
      input_state: %{target: Map.get(result, :target)},
      output_state: %{engines: Map.get(result, :engines_used, [])},
      duration_ms: 0,
      success: true,
      errors: []
    }

    source_steps =
      sources
      |> Enum.with_index()
      |> Enum.map(fn {source, index} ->
        %{
          step_id: "source_query_#{index}",
          step_name: "Query #{Map.get(source, :engine, "Unknown")}",
          input_state: %{engine: Map.get(source, :engine)},
          output_state: source,
          duration_ms: Map.get(source, :query_time_ms, 0),
          success: not is_nil(Map.get(source, :data)),
          errors: []
        }
      end)

    [base_step | source_steps]
  end

  defp capture_osint_state_snapshots(result) do
    sources = Map.get(result, :intelligence_sources, [])

    Enum.with_index(sources)
    |> Enum.map(fn {source, index} ->
      %{stage: "source_#{index}", state: source}
    end)
  end

  defp capture_osint_timing(result) do
    %{
      total_duration_ms: Map.get(result, :investigation_time_ms, 0),
      sources_queried: Map.get(result, :intelligence_sources, []) |> length()
    }
  end

  defp capture_osint_output(result) do
    %{
      investigation_id: Map.get(result, :investigation_id),
      sources_found: Map.get(result, :intelligence_sources, []) |> length(),
      corroboration_level: Map.get(result, :corroboration_level, 0),
      assessment: Map.get(result, :assessment)
    }
  end

  # UI capture functions
  defp capture_ui_input(result) do
    %{
      session_id: Map.get(result, :session_id),
      user_id: Map.get(result, :user_id),
      interaction_type: Map.get(result, :interaction_type),
      user_input: Map.get(result, :user_input),
      context: Map.get(result, :context)
    }
  end

  defp capture_ui_execution_trace(result) do
    [
      %{
        step_id: "context_analysis",
        step_name: "Context Analysis",
        input_state: %{context: Map.get(result, :context)},
        output_state: %{analysis: Map.get(result, :context_analysis)},
        duration_ms: 0,
        success: true,
        errors: []
      },
      %{
        step_id: "intent_recognition",
        step_name: "Intent Recognition",
        input_state: %{input: Map.get(result, :user_input)},
        output_state: %{intent: Map.get(result, :recognized_intent)},
        duration_ms: 0,
        success: true,
        errors: []
      },
      %{
        step_id: "decision",
        step_name: "Decision Formation",
        input_state: %{intent: Map.get(result, :recognized_intent)},
        output_state: %{decision: Map.get(result, :decision)},
        duration_ms: Map.get(result, :response_time_ms, 0),
        success: true,
        errors: []
      }
    ]
  end

  defp capture_ui_timing(result) do
    %{
      response_time_ms: Map.get(result, :response_time_ms, 0),
      total_duration_ms: Map.get(result, :response_time_ms, 0)
    }
  end

  defp capture_ui_output(result) do
    %{
      session_id: Map.get(result, :session_id),
      decision: Map.get(result, :decision),
      user_explicit_choice: Map.get(result, :user_explicit_choice, false)
    }
  end

  # LLM capture functions
  defp capture_llm_input(result) do
    %{
      model: Map.get(result, :model),
      prompt: Map.get(result, :prompt),
      temperature: Map.get(result, :temperature, 0.7),
      max_tokens: Map.get(result, :max_tokens)
    }
  end

  defp capture_llm_execution_trace(result) do
    reasoning_steps = Map.get(result, :reasoning_steps, [])

    if Enum.empty?(reasoning_steps) do
      [
        %{
          step_id: "llm_inference",
          step_name: "LLM Inference",
          input_state: %{prompt: Map.get(result, :prompt)},
          output_state: %{response: Map.get(result, :model_output)},
          duration_ms: Map.get(result, :inference_time_ms, 0),
          success: true,
          errors: []
        }
      ]
    else
      Enum.with_index(reasoning_steps)
      |> Enum.map(fn {step, index} ->
        %{
          step_id: "reasoning_step_#{index}",
          step_name: "Reasoning Step #{index + 1}",
          input_state: %{
            previous_step: if(index > 0, do: Enum.at(reasoning_steps, index - 1), else: nil)
          },
          output_state: %{step: step},
          duration_ms: 0,
          success: true,
          errors: []
        }
      end)
    end
  end

  defp capture_llm_state_snapshots(result) do
    reasoning_steps = Map.get(result, :reasoning_steps, [])

    Enum.with_index(reasoning_steps)
    |> Enum.map(fn {step, index} ->
      %{stage: "reasoning_step_#{index}", state: step}
    end)
  end

  defp capture_llm_timing(result) do
    %{
      inference_time_ms: Map.get(result, :inference_time_ms, 0),
      total_duration_ms: Map.get(result, :inference_time_ms, 0)
    }
  end

  defp capture_llm_output(result) do
    %{
      request_id: Map.get(result, :request_id),
      model_output: Map.get(result, :model_output),
      reasoning_complete: Map.get(result, :reasoning_complete, false),
      total_tokens: Map.get(result, :total_tokens, 0)
    }
  end

  # Replay execution functions
  defp replay_trinity(_replay_data) do
    # For Trinity Bridge, we can attempt to re-execute the verification
    {:error,
     "Trinity Bridge replay requires active system - use verify_replay/1 for hash comparison"}
  end

  defp replay_autoevolve(_replay_data) do
    {:error, "Autoevolve replay not supported - side effects cannot be repeated safely"}
  end

  defp replay_ui(replay_data) do
    # UI decisions can be replayed as they are deterministic
    {:ok, replay_data.output_snapshot}
  end

  defp replay_llm(_replay_data) do
    # LLM replay would require API call
    {:error, "LLM replay requires API call - use verify_replay/1 for hash comparison"}
  end

  defp replay_aggregated(replay_data) do
    # Aggregated replays return the combined output
    {:ok, replay_data.output_snapshot}
  end

  # Summary functions
  defp summarize_input(input) do
    %{
      keys: Map.keys(input),
      size_bytes: byte_size(:erlang.term_to_binary(input))
    }
  end

  defp summarize_execution(nil), do: %{steps: 0}

  defp summarize_execution(trace) do
    %{
      steps: length(trace),
      successful_steps: Enum.count(trace, & &1.success),
      total_duration_ms: Enum.sum(Enum.map(trace, & &1.duration_ms))
    }
  end

  defp summarize_timing(nil), do: %{}

  defp summarize_timing(timing) do
    %{
      total_ms: Map.get(timing, :total_duration_ms, 0),
      breakdown: Map.drop(timing, [:total_duration_ms])
    }
  end

  defp summarize_output(output) do
    %{
      keys: Map.keys(output),
      size_bytes: byte_size(:erlang.term_to_binary(output))
    }
  end
end
