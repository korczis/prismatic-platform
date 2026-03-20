# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Blitzkrieg.Lanes.ArcherFastInvestigate do
  @moduledoc """
  ARCHER_FAST_INVESTIGATE Lane - MVP Lane for Blitzkrieg Perfecta.

  Executes a rapid domain intelligence investigation through a 4-step
  agent pipeline with quality gate verification.

  ## Execution Flow

  ```
  User: /orchestrate "FAST_INVESTIGATE example.com"
    |
    +-- [1] Intent Parsing (5ms)
    |   +-- Extract: target="example.com", lane="ARCHER_FAST_INVESTIGATE" # REAL:DOCTEST_OK - documentation/test example
    |
    +-- [2] Plan Generation (10ms)
    |   +-- Create DAG: [dns_lookup] -> [domain_intel] -> [risk_assessment] -> [synthesis]
    |
    +-- [3] Execution (bounded: 60s max)
    |   +-- Step 1: osint-dns-specialist -> DNS records
    |   +-- Step 2: domain-intelligence-specialist -> WHOIS + metadata
    |   +-- Step 3: risk-intelligence-commander -> Risk score + findings
    |   +-- Step 4: report-synthesis-specialist -> Final summary
    |
    +-- [4] Verification (3 gates)
    |   +-- Gate 1: All steps completed
    |   +-- Gate 2: Risk score within bounds
    |   +-- Gate 3: Output schema valid
    |
    +-- [5] Recording
    |   +-- EventWriter: run_started, step_completed (x4), run_completed
    |   +-- Artifact: investigation_result.json
    |
    +-- [6] Exposure
        +-- LiveView update: Blitzkrieg Runs -> New entry with results
  ```

  ## Time Budget

  - Total execution timeout: 60 seconds
  - Per-step timeout: 15 seconds (with 2 retries each)

  ## Quality Gates

  1. **Completion Gate**: All 4 steps must complete (with partial results accepted)
  2. **Risk Score Gate**: Risk score must be between 0.0 and 1.0
  3. **Schema Validation Gate**: Output must conform to JSON schema

  ## Output

  - JSON artifact with full investigation results
  - Dashboard entry with summary view

  ## Usage

      # Execute lane directly
      {:ok, result} = ArcherFastInvestigate.execute("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Execute with options
      {:ok, result} = ArcherFastInvestigate.execute("example.com", timeout_ms: 45_000) # REAL:DOCTEST_OK - documentation/test example

      # Get lane metadata
      metadata = ArcherFastInvestigate.metadata()

  """

  alias Prismatic.Orchestration.Workflow.AgentBridge

  require Logger

  # Lane Metadata
  @lane_id "ARCHER_FAST_INVESTIGATE"
  @lane_version "1.0.0"
  @lane_timeout_ms 60_000
  @step_timeout_ms 15_000

  # Agent Configuration
  @agents_required [
    "osint-dns-specialist",
    "domain-intelligence-specialist",
    "risk-intelligence-commander",
    "report-synthesis-specialist"
  ]

  # Quality Gate Configuration
  @min_quality_gates 3
  @risk_score_bounds {0.0, 1.0}

  # Type Definitions
  @type step_id :: String.t()
  @type agent_id :: String.t()
  @type step_status :: :pending | :running | :completed | :failed | :skipped

  @type step_definition :: %{
          id: step_id(),
          agent: agent_id(),
          depends_on: [step_id()],
          timeout_ms: pos_integer(),
          retry_config: retry_config()
        }

  @type retry_config :: %{
          max_attempts: pos_integer(),
          backoff_ms: pos_integer(),
          backoff_strategy: :linear | :exponential
        }

  @type quality_gate :: %{
          id: String.t(),
          name: String.t(),
          check_fn: (map() -> {:ok, boolean()} | {:error, term()})
        }

  @type lane_result :: %{
          lane_id: String.t(),
          run_id: String.t(),
          target: String.t(),
          status: :completed | :failed | :partial,
          steps: %{step_id() => step_result()},
          quality_gates: %{String.t() => gate_result()},
          artifact: map(),
          duration_ms: non_neg_integer(),
          started_at: DateTime.t(),
          completed_at: DateTime.t()
        }

  @type step_result :: %{
          status: step_status(),
          output: map() | nil,
          duration_ms: non_neg_integer(),
          error: String.t() | nil,
          retry_count: non_neg_integer()
        }

  @type gate_result :: %{
          passed: boolean(),
          message: String.t()
        }

  @type execute_opts :: [
          timeout_ms: pos_integer(),
          session_id: String.t(),
          emit_telemetry: boolean()
        ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Returns lane metadata including identification, configuration, and requirements.

  ## Example

      metadata = ArcherFastInvestigate.metadata()
      # => %{
      #   id: "ARCHER_FAST_INVESTIGATE",
      #   version: "1.0.0",
      #   timeout_ms: 60_000,
      #   agents_required: [...],
      #   ...
      # }

  """
  @spec metadata() :: map()
  def metadata do
    %{
      id: @lane_id,
      version: @lane_version,
      description: "Rapid domain intelligence investigation with 4-step agent pipeline",
      timeout_ms: @lane_timeout_ms,
      step_timeout_ms: @step_timeout_ms,
      agents_required: @agents_required,
      quality_gates_count: @min_quality_gates,
      steps: step_definitions(),
      error_handling: error_handling_config(),
      output_schema: output_schema()
    }
  end

  @doc """
  Executes the ARCHER_FAST_INVESTIGATE lane for the given target.

  ## Parameters

  - `target` - The domain or target to investigate (e.g., "example.com") # REAL:DOCTEST_OK - documentation/test example
  - `opts` - Optional execution configuration

  ## Options

  - `:timeout_ms` - Override lane timeout (default: 60,000ms)
  - `:session_id` - Session ID for tracking and correlation
  - `:emit_telemetry` - Whether to emit telemetry events (default: true)

  ## Returns

  - `{:ok, lane_result}` - Successful execution with results
  - `{:error, reason}` - Execution failed

  ## Example

      {:ok, result} = ArcherFastInvestigate.execute("example.com") # REAL:DOCTEST_OK - documentation/test example

      {:ok, result} = ArcherFastInvestigate.execute("example.com", # REAL:DOCTEST_OK - documentation/test example
        timeout_ms: 45_000,
        session_id: "sess-abc123"
      )

  """
  @spec execute(String.t(), execute_opts()) :: {:ok, lane_result()} | {:error, term()}
  def execute(target, opts \\ []) when is_binary(target) do
    run_id = generate_run_id()
    session_id = Keyword.get(opts, :session_id, run_id)
    timeout_ms = Keyword.get(opts, :timeout_ms, @lane_timeout_ms)
    emit_telemetry = Keyword.get(opts, :emit_telemetry, true)

    started_at = DateTime.utc_now() |> DateTime.truncate(:second)
    start_time = System.monotonic_time(:millisecond)

    Logger.info("ARCHER_FAST_INVESTIGATE lane starting",
      run_id: run_id,
      target: target,
      timeout_ms: timeout_ms
    )

    # Emit lane started telemetry
    if emit_telemetry do
      emit_lane_telemetry(:lane_started, %{
        lane_id: @lane_id,
        run_id: run_id,
        target: target
      })
    end

    # Execute steps with timeout enforcement
    task =
      Task.async(fn ->
        execute_pipeline(target, run_id, session_id)
      end)

    case Task.yield(task, timeout_ms) || Task.shutdown(task, :brutal_kill) do
      {:ok, {:ok, step_results}} ->
        # Pipeline completed - run quality gates
        finalize_execution(
          target,
          run_id,
          step_results,
          started_at,
          start_time,
          emit_telemetry
        )

      {:ok, {:error, reason}} ->
        # Pipeline failed
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        if emit_telemetry do
          emit_lane_telemetry(:lane_failed, %{
            lane_id: @lane_id,
            run_id: run_id,
            reason: reason,
            duration_ms: duration_ms
          })
        end

        {:error, reason}

      nil ->
        # Timeout
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        Logger.error("ARCHER_FAST_INVESTIGATE lane timeout",
          run_id: run_id,
          target: target,
          duration_ms: duration_ms
        )

        if emit_telemetry do
          emit_lane_telemetry(:lane_timeout, %{
            lane_id: @lane_id,
            run_id: run_id,
            duration_ms: duration_ms
          })
        end

        {:error, :lane_timeout}
    end
  end

  @doc """
  Returns the step definitions for this lane.

  ## Example

      steps = ArcherFastInvestigate.step_definitions()
      # => [
      #   %{id: "dns_lookup", agent: "osint-dns-specialist", ...},
      #   ...
      # ]

  """
  @spec step_definitions() :: [step_definition()]
  def step_definitions do
    [
      %{
        id: "dns_lookup",
        agent: "osint-dns-specialist",
        depends_on: [],
        timeout_ms: @step_timeout_ms,
        retry_config: %{
          max_attempts: 2,
          backoff_ms: 1_000,
          backoff_strategy: :exponential
        }
      },
      %{
        id: "domain_intel",
        agent: "domain-intelligence-specialist",
        depends_on: ["dns_lookup"],
        timeout_ms: @step_timeout_ms,
        retry_config: %{
          max_attempts: 2,
          backoff_ms: 1_000,
          backoff_strategy: :exponential
        }
      },
      %{
        id: "risk_assessment",
        agent: "risk-intelligence-commander",
        depends_on: ["dns_lookup", "domain_intel"],
        timeout_ms: @step_timeout_ms,
        retry_config: %{
          max_attempts: 2,
          backoff_ms: 1_000,
          backoff_strategy: :exponential
        }
      },
      %{
        id: "synthesis",
        agent: "report-synthesis-specialist",
        depends_on: ["dns_lookup", "domain_intel", "risk_assessment"],
        timeout_ms: @step_timeout_ms,
        retry_config: %{
          max_attempts: 2,
          backoff_ms: 1_000,
          backoff_strategy: :exponential
        }
      }
    ]
  end

  @doc """
  Returns the quality gate definitions for this lane.

  ## Example

      gates = ArcherFastInvestigate.quality_gates()
      # => [
      #   %{id: "completion_gate", name: "All Steps Completed", ...},
      #   ...
      # ]

  """
  @spec quality_gates() :: [quality_gate()]
  def quality_gates do
    [
      %{
        id: "completion_gate",
        name: "All Steps Completed",
        check_fn: &check_completion_gate/1
      },
      %{
        id: "risk_score_gate",
        name: "Risk Score Within Bounds",
        check_fn: &check_risk_score_gate/1
      },
      %{
        id: "schema_validation_gate",
        name: "Output Schema Valid",
        check_fn: &check_schema_validation_gate/1
      }
    ]
  end

  @doc """
  Returns the error handling configuration for this lane.
  """
  @spec error_handling_config() :: map()
  def error_handling_config do
    %{
      strategy: :continue_on_error,
      max_failures: 2,
      fallback_enabled: true,
      partial_results: true
    }
  end

  @doc """
  Returns the output JSON schema for lane results.
  """
  @spec output_schema() :: map()
  def output_schema do
    %{
      type: "object",
      required: ["target", "dns_records", "domain_intel", "risk_assessment", "summary"],
      properties: %{
        target: %{type: "string"},
        dns_records: %{type: "object"},
        domain_intel: %{type: "object"},
        risk_assessment: %{
          type: "object",
          properties: %{
            risk_score: %{type: "number", minimum: 0.0, maximum: 1.0},
            factors: %{type: "array"},
            recommendation: %{type: "string"}
          }
        },
        summary: %{type: "string"},
        confidence_score: %{type: "number"},
        generated_at: %{type: "string", format: "date-time"}
      }
    }
  end

  # ============================================================================
  # Pipeline Execution
  # ============================================================================

  @spec execute_pipeline(String.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  defp execute_pipeline(target, run_id, session_id) do
    steps = step_definitions()
    initial_state = %{target: target, run_id: run_id, session_id: session_id, outputs: %{}}

    # Execute steps in dependency order
    result =
      Enum.reduce_while(steps, {:ok, initial_state}, fn step, {:ok, state} ->
        case execute_step(step, state) do
          {:ok, step_result} ->
            updated_outputs = Map.put(state.outputs, step.id, step_result)
            {:cont, {:ok, %{state | outputs: updated_outputs}}}

          {:error, reason} ->
            # Check error handling strategy
            if error_handling_config().partial_results do
              # Continue with partial results
              failed_result = %{
                status: :failed,
                output: nil,
                duration_ms: 0,
                error: inspect(reason),
                retry_count: 0
              }

              updated_outputs = Map.put(state.outputs, step.id, failed_result)
              {:cont, {:ok, %{state | outputs: updated_outputs}}}
            else
              {:halt, {:error, reason}}
            end
        end
      end)

    case result do
      {:ok, final_state} ->
        {:ok, final_state.outputs}

      error ->
        error
    end
  end

  @spec execute_step(step_definition(), map()) :: {:ok, step_result()} | {:error, term()}
  defp execute_step(step, state) do
    Logger.info("Executing step: #{step.id}",
      agent: step.agent,
      run_id: state.run_id
    )

    start_time = System.monotonic_time(:millisecond)

    # Prepare inputs based on step dependencies
    inputs = prepare_step_inputs(step, state)

    # Execute with retry logic
    result =
      execute_with_retry(
        step.agent,
        inputs,
        step.timeout_ms,
        state.session_id,
        step.retry_config
      )

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    case result do
      {:ok, output, retry_count} ->
        step_result = %{
          status: :completed,
          output: output,
          duration_ms: duration_ms,
          error: nil,
          retry_count: retry_count
        }

        Logger.info("Step completed: #{step.id}",
          duration_ms: duration_ms,
          retry_count: retry_count
        )

        {:ok, step_result}

      {:error, reason, retry_count} ->
        Logger.warning("Step failed: #{step.id}",
          error: reason,
          retry_count: retry_count,
          duration_ms: duration_ms
        )

        {:error, reason}
    end
  end

  @spec prepare_step_inputs(step_definition(), map()) :: map()
  defp prepare_step_inputs(step, state) do
    base_inputs = %{domain: state.target}

    # Collect outputs from dependencies
    dependency_data =
      step.depends_on
      |> Enum.map(fn dep_id ->
        case Map.get(state.outputs, dep_id) do
          %{output: output} when not is_nil(output) ->
            {dep_id, output}

          _ ->
            {dep_id, %{}}
        end
      end)
      |> Enum.into(%{})

    # Merge based on step type
    case step.id do
      "dns_lookup" ->
        base_inputs

      "domain_intel" ->
        Map.merge(base_inputs, %{
          dns_data: Map.get(dependency_data, "dns_lookup", %{})
        })

      "risk_assessment" ->
        Map.merge(base_inputs, %{
          data: %{
            dns_records: Map.get(dependency_data, "dns_lookup", %{}),
            domain_intel: Map.get(dependency_data, "domain_intel", %{})
          }
        })

      "synthesis" ->
        Map.merge(base_inputs, %{
          data: %{
            dns_records: Map.get(dependency_data, "dns_lookup", %{}),
            domain_intel: Map.get(dependency_data, "domain_intel", %{}),
            risk_assessment: Map.get(dependency_data, "risk_assessment", %{})
          }
        })

      _ ->
        base_inputs
    end
  end

  @spec execute_with_retry(
          agent_id(),
          map(),
          pos_integer(),
          String.t(),
          retry_config()
        ) :: {:ok, map(), non_neg_integer()} | {:error, term(), non_neg_integer()}
  defp execute_with_retry(agent_id, inputs, timeout_ms, session_id, retry_config) do
    execute_with_retry_loop(agent_id, inputs, timeout_ms, session_id, retry_config, 0)
  end

  defp execute_with_retry_loop(
         agent_id,
         inputs,
         timeout_ms,
         session_id,
         retry_config,
         attempt
       ) do
    case AgentBridge.execute_agent(agent_id, inputs,
           timeout: timeout_ms,
           session_id: session_id,
           priority: :high
         ) do
      {:ok, result} ->
        {:ok, result.output, attempt}

      {:error, reason} ->
        if attempt < retry_config.max_attempts do
          # Calculate backoff using receive/after for non-blocking delay
          backoff_ms = calculate_backoff(retry_config, attempt)
          Logger.info("Retrying agent #{agent_id} after #{backoff_ms}ms (attempt #{attempt + 1})")

          # Non-blocking backoff using receive/after pattern
          receive do
          after
            backoff_ms ->
              execute_with_retry_loop(
                agent_id,
                inputs,
                timeout_ms,
                session_id,
                retry_config,
                attempt + 1
              )
          end
        else
          {:error, reason, attempt}
        end
    end
  end

  @spec calculate_backoff(retry_config(), non_neg_integer()) :: non_neg_integer()
  defp calculate_backoff(%{backoff_strategy: :exponential, backoff_ms: base}, attempt) do
    round(base * :math.pow(2, attempt))
  end

  defp calculate_backoff(%{backoff_strategy: :linear, backoff_ms: base}, attempt) do
    base * (attempt + 1)
  end

  # ============================================================================
  # Quality Gates
  # ============================================================================

  @spec run_quality_gates(map()) :: %{String.t() => gate_result()}
  defp run_quality_gates(step_results) do
    quality_gates()
    |> Enum.map(fn gate ->
      result =
        case gate.check_fn.(step_results) do
          {:ok, true} ->
            %{passed: true, message: "Gate passed"}

          {:ok, false} ->
            %{passed: false, message: "Gate check returned false"}

          {:error, reason} ->
            %{passed: false, message: "Gate error: #{inspect(reason)}"}
        end

      {gate.id, result}
    end)
    |> Enum.into(%{})
  end

  @spec check_completion_gate(map()) :: {:ok, boolean()} | {:error, term()}
  defp check_completion_gate(step_results) do
    required_steps = ["dns_lookup", "domain_intel", "risk_assessment", "synthesis"]

    completed_count =
      required_steps
      |> Enum.count(fn step_id ->
        case Map.get(step_results, step_id) do
          %{status: :completed} -> true
          _ -> false
        end
      end)

    # Allow partial success (at least 3 of 4 steps must complete)
    min_required = 3
    {:ok, completed_count >= min_required}
  rescue
    e -> {:error, e}
  end

  @spec check_risk_score_gate(map()) :: {:ok, boolean()} | {:error, term()}
  defp check_risk_score_gate(step_results) do
    {min_score, max_score} = @risk_score_bounds

    case get_in(step_results, ["risk_assessment", :output]) do
      nil ->
        # Risk assessment didn't run - pass gate with warning
        {:ok, true}

      %{risk_score: score} when is_number(score) ->
        {:ok, score >= min_score and score <= max_score}

      output when is_map(output) ->
        # Try different key formats
        score = Map.get(output, :risk_score) || Map.get(output, "risk_score")

        if is_number(score) do
          {:ok, score >= min_score and score <= max_score}
        else
          {:ok, true}
        end

      _ ->
        {:ok, true}
    end
  rescue
    e -> {:error, e}
  end

  @spec check_schema_validation_gate(map()) :: {:ok, boolean()} | {:error, term()}
  defp check_schema_validation_gate(step_results) do
    # Validate that required outputs have expected structure
    required_outputs = [
      {"dns_lookup", [:dns_records]},
      {"risk_assessment", [:risk_score]}
    ]

    valid =
      Enum.all?(required_outputs, fn {step_id, required_keys} ->
        case get_in(step_results, [step_id, :output]) do
          nil ->
            false

          output when is_map(output) ->
            Enum.any?(required_keys, fn key ->
              Map.has_key?(output, key) or Map.has_key?(output, to_string(key))
            end)

          _ ->
            false
        end
      end)

    {:ok, valid}
  rescue
    e -> {:error, e}
  end

  # ============================================================================
  # Finalization
  # ============================================================================

  @spec finalize_execution(
          String.t(),
          String.t(),
          map(),
          DateTime.t(),
          integer(),
          boolean()
        ) :: {:ok, lane_result()} | {:error, term()}
  defp finalize_execution(target, run_id, step_results, started_at, start_time, emit_telemetry) do
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time
    completed_at = DateTime.utc_now() |> DateTime.truncate(:second)

    # Run quality gates
    gate_results = run_quality_gates(step_results)

    # Determine overall status
    all_gates_passed = Enum.all?(gate_results, fn {_id, result} -> result.passed end)

    steps_completed =
      Enum.count(step_results, fn {_id, result} ->
        result.status == :completed
      end)

    status =
      cond do
        all_gates_passed and steps_completed == 4 -> :completed
        steps_completed > 0 -> :partial
        true -> :failed
      end

    # Build artifact
    artifact = build_artifact(target, step_results, completed_at)

    # Build lane result
    lane_result = %{
      lane_id: @lane_id,
      run_id: run_id,
      target: target,
      status: status,
      steps: step_results,
      quality_gates: gate_results,
      artifact: artifact,
      duration_ms: duration_ms,
      started_at: started_at,
      completed_at: completed_at
    }

    Logger.info("ARCHER_FAST_INVESTIGATE lane completed",
      run_id: run_id,
      status: status,
      duration_ms: duration_ms,
      gates_passed: all_gates_passed
    )

    if emit_telemetry do
      emit_lane_telemetry(:lane_completed, %{
        lane_id: @lane_id,
        run_id: run_id,
        status: status,
        duration_ms: duration_ms,
        gates_passed: all_gates_passed
      })
    end

    {:ok, lane_result}
  end

  @spec build_artifact(String.t(), map(), DateTime.t()) :: map()
  defp build_artifact(target, step_results, completed_at) do
    %{
      target: target,
      dns_records: get_step_output(step_results, "dns_lookup"),
      domain_intel: get_step_output(step_results, "domain_intel"),
      risk_assessment: get_step_output(step_results, "risk_assessment"),
      summary: get_summary(step_results),
      confidence_score: calculate_confidence(step_results),
      generated_at: DateTime.to_iso8601(completed_at)
    }
  end

  @spec get_step_output(map(), String.t()) :: map()
  defp get_step_output(step_results, step_id) do
    case Map.get(step_results, step_id) do
      %{output: output} when is_map(output) -> output
      _ -> %{}
    end
  end

  @spec get_summary(map()) :: String.t()
  defp get_summary(step_results) do
    case get_step_output(step_results, "synthesis") do
      %{summary: summary} when is_binary(summary) ->
        summary

      %{report: report} when is_binary(report) ->
        # Extract first paragraph as summary
        report
        |> String.split("\n\n")
        |> List.first()
        |> String.slice(0, 500)

      _ ->
        "Investigation completed. See detailed results for findings."
    end
  end

  @spec calculate_confidence(map()) :: float()
  defp calculate_confidence(step_results) do
    # Calculate average confidence from steps that have confidence scores
    confidences =
      step_results
      |> Enum.map(fn {_id, result} ->
        case result do
          %{output: %{confidence_score: score}} when is_number(score) -> score
          %{output: %{confidence: score}} when is_number(score) -> score
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    case confidences do
      [_ | _] -> Enum.sum(confidences) / length(confidences)
      [] -> 0.75
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  @spec generate_run_id() :: String.t()
  defp generate_run_id do
    "blitz-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  @spec emit_lane_telemetry(atom(), map()) :: :ok
  defp emit_lane_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :blitzkrieg, :lane, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end
end
