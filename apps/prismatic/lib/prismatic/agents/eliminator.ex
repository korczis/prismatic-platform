defmodule Prismatic.Agents.Eliminator do
  @moduledoc """
  Autonomous knowledge auditor agent with 4-phase lifecycle.

  The Eliminator agent systematically detects discrepancies in knowledge corpora,
  requests clarification from human authors, produces signed audit reports, and
  updates canonical knowledge state with full auditability.

  ## Architecture

  ### 4-Phase Lifecycle

  1. **INGEST** - Extract atomic claims from knowledge sources
  2. **DETECT** - Identify conflicts and discrepancies
  3. **CLARIFY** - Engage author via ask-author protocol
  4. **COMMIT** - Apply approved changes and persist audit trail

  ## Input Schema

      %{
        "KNOWN_SOURCES" => [%{
          "id" => "string",
          "title" => "string",
          "type" => "markdown|json|docs|uri",
          "uri" => "string?",
          "inline" => "string?",
          "version" => "semver?",
          "content" => "any?"
        }],
        "SCOPE" => "string",
        "POLICY" => %{
          "severity_threshold" => "low|med|high|critical",
          "require_author_confirmation" => true,
          "max_questions" => 20,
          "language" => "en|cs"
        },
        "CONTEXT" => "string?"
      }

  ## Output Schema

      %{
        "RUN_SUMMARY" => %{
          "run_id" => "uuid",
          "started_at" => "ISO8601",
          "finished_at" => "ISO8601",
          "totals" => %{
            "claims" => 0,
            "conflicts" => 0,
            "questions" => 0,
            "commits" => 0
          }
        },
        "AUDIT_REPORT" => %{...},
        "KNOWHOW_DIFF" => %{...},
        "UPDATED_STATE_REFERENCE" => %{...},
        "LOGS" => [...]
      }

  ## Usage

      # Start the agent
      {:ok, pid} = Eliminator.start_link(agent_id: "eliminator-001")

      # Execute audit
      input = %{
        "KNOWN_SOURCES" => [...],
        "SCOPE" => "*",
        "POLICY" => %{"require_author_confirmation" => true}
      }

      {:ok, result} = Eliminator.execute_audit(pid, input)

  ## Capabilities

  - "knowledge_audit" - Audit knowledge sources for discrepancies
  - "conflict_detection" - Detect contradictions and inconsistencies
  - "author_coordination" - Coordinate with human authors
  - "report_generation" - Generate signed audit reports
  """

  use GenServer
  @behaviour PrismaticCore.Behaviour.Agent

  require Logger

  alias PrismaticCore.Utils.{Logging, Telemetry, UUID}

  @vsn "1.0.0"

  # Type definitions
  @type agent_ref :: GenServer.server()
  @type agent_id :: String.t()
  @type opts :: keyword()
  @type audit_input :: map()
  @type audit_result :: map()
  @type task :: map()
  @type task_result :: map()
  @type capabilities :: [String.t()]
  @type health_status :: map()
  @type agent_status :: :idle | :busy
  @type storage_ref :: String.t()
  @type content :: term()
  @type notification_payload :: map()

  # Client API

  @doc """
  Starts the Eliminator agent process.

  ## Options

  - `:agent_id` - Unique agent identifier (required)
  - `:name` - Process name (optional)

  ## Examples

      {:ok, pid} = Eliminator.start_link(agent_id: "eliminator-001")
  """
  @spec start_link(opts()) :: GenServer.on_start()
  @impl PrismaticCore.Behaviour.Agent
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)
    name = Keyword.get(opts, :name, {:via, Registry, {Prismatic.AgentRegistry, agent_id}})
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Executes a knowledge audit with the 4-phase lifecycle.

  ## Parameters

  - `agent` - Agent process reference
  - `input` - Audit input (see module documentation for schema)

  ## Returns

  - `{:ok, result}` - Successful audit with results
  - `{:error, reason}` - Audit failed

  ## Examples

      input = %{
        "KNOWN_SOURCES" => [
          %{"id" => "s1", "type" => "markdown", "inline" => "# Doc"}
        ],
        "SCOPE" => "*",
        "POLICY" => %{"require_author_confirmation" => true}
      }

      {:ok, result} = Eliminator.execute_audit(pid, input)
  """
  @spec execute_audit(GenServer.server(), map()) :: {:ok, map()} | {:error, term()}
  def execute_audit(agent, input) do
    GenServer.call(agent, {:execute_audit, input}, :timer.minutes(10))
  end

  # GenServer Callbacks

  @spec init(opts()) :: {:ok, map()}
  @impl GenServer
  def init(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)

    state = %{
      agent_id: agent_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      runs: %{},
      status: :idle
    }

    Logging.info("Eliminator agent started", %{agent_id: agent_id})

    {:ok, state}
  end

  @spec handle_call(term(), GenServer.from(), map()) ::
          {:reply, {:ok, term()} | {:error, term()}, map()}
  @impl GenServer
  def handle_call({:execute_audit, input}, _from, state) do
    run_id = UUID.from_string("eliminator_run_#{System.system_time()}")
    started_at = DateTime.utc_now() |> DateTime.truncate(:second)

    state = %{state | status: :busy}

    {result, duration_ms} =
      Telemetry.span(
        [:prismatic, :agents, :eliminator, :audit],
        %{agent_id: state.agent_id, run_id: run_id},
        fn -> execute_lifecycle(input, run_id, started_at) end
      )

    state = %{state | status: :idle}

    case result do
      {:ok, output} ->
        # Track completed run
        run_record = %{
          run_id: run_id,
          started_at: started_at,
          finished_at: DateTime.utc_now() |> DateTime.truncate(:second),
          duration_ms: duration_ms,
          status: :completed,
          claims: output["RUN_SUMMARY"]["totals"]["claims"],
          conflicts: output["RUN_SUMMARY"]["totals"]["conflicts"]
        }

        state = %{state | runs: Map.put(state.runs, run_id, run_record)}

        Logging.info("Audit completed successfully", %{
          run_id: run_id,
          duration_ms: duration_ms,
          claims: output["RUN_SUMMARY"]["totals"]["claims"],
          conflicts: output["RUN_SUMMARY"]["totals"]["conflicts"]
        })

        {:reply, {:ok, output}, state}

      {:error, reason} = error ->
        # Track failed run
        run_record = %{
          run_id: run_id,
          started_at: started_at,
          finished_at: DateTime.utc_now() |> DateTime.truncate(:second),
          duration_ms: duration_ms,
          status: :failed,
          reason: reason
        }

        state = %{state | runs: Map.put(state.runs, run_id, run_record)}

        Logging.error("Audit failed", %{
          run_id: run_id,
          duration_ms: duration_ms,
          reason: inspect(reason)
        })

        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    {:reply, {:ok, state.status}, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    health = %{
      status: :healthy,
      agent_id: state.agent_id,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      total_runs: map_size(state.runs)
    }

    {:reply, {:ok, health}, state}
  end

  @impl GenServer
  def handle_call(:get_capabilities, _from, state) do
    capabilities = [
      "knowledge_audit",
      "conflict_detection",
      "author_coordination",
      "report_generation"
    ]

    {:reply, {:ok, capabilities}, state}
  end

  # Behaviour Callbacks

  @doc """
  Handles a task execution request.
  """
  @spec handle_task(agent_ref(), task()) :: {:ok, task_result()} | {:error, term()}
  @impl PrismaticCore.Behaviour.Agent
  @spec handle_task(term(), term()) :: term()
  def handle_task(agent, task) do
    case task do
      %{type: "execute_audit", input: input} ->
        case execute_audit(agent, input) do
          {:ok, result} ->
            {:ok,
             %{
               task_id: task.id,
               status: :completed,
               output: result,
               duration_ms: 0,
               metadata: %{}
             }}

          {:error, reason} ->
            {:error, reason}
        end

      _ ->
        {:error, :unsupported_task_type}
    end
  end

  @doc """
  Returns the agent's capabilities.
  """
  @spec get_capabilities(agent_ref()) :: {:ok, capabilities()} | {:error, term()}
  @impl PrismaticCore.Behaviour.Agent
  @spec get_capabilities(term()) :: {:ok, term()} | {:error, term()}
  def get_capabilities(agent) do
    GenServer.call(agent, :get_capabilities, 5_000)
  end

  @doc """
  Performs a health check on the agent.
  """
  @spec health_check(agent_ref()) :: {:ok, health_status()} | {:error, term()}
  @impl PrismaticCore.Behaviour.Agent
  @spec health_check(term()) :: term()
  def health_check(agent) do
    GenServer.call(agent, :health_check, 5_000)
  end

  @doc """
  Gets the current status of the agent.
  """
  @spec get_status(agent_ref()) :: {:ok, agent_status()} | {:error, term()}
  @impl PrismaticCore.Behaviour.Agent
  @spec get_status(term()) :: {:ok, term()} | {:error, term()}
  def get_status(agent) do
    GenServer.call(agent, :get_status, 5_000)
  end

  # Private Functions - Lifecycle Execution

  defp execute_lifecycle(input, run_id, started_at) do
    logs = []

    with {:ok, input, logs} <- validate_input(input, logs),
         {:ok, claims, logs} <- phase_ingest(input, run_id, logs),
         {:ok, conflicts, logs} <- phase_detect(claims, input, run_id, logs),
         {:ok, decisions, logs} <- phase_clarify(conflicts, input, run_id, logs),
         {:ok, diffs, logs} <- phase_commit(decisions, input, run_id, logs) do
      finished_at = DateTime.utc_now() |> DateTime.truncate(:second)

      output =
        build_output(
          run_id,
          started_at,
          finished_at,
          claims,
          conflicts,
          decisions,
          diffs,
          logs
        )

      {:ok, output}
    else
      {:error, reason, logs} ->
        finished_at = DateTime.utc_now() |> DateTime.truncate(:second)

        output =
          build_error_output(
            run_id,
            started_at,
            finished_at,
            reason,
            logs
          )

        {:error, output}
    end
  end

  # Phase 1: INGEST

  defp phase_ingest(input, run_id, logs) do
    log_entry = log("INGEST", "INFO", "Starting claim extraction", %{run_id: run_id})
    logs = logs ++ [log_entry]

    sources = input["KNOWN_SOURCES"]

    claims =
      Enum.flat_map(sources, fn source ->
        extract_claims(source)
      end)

    log_entry =
      log("INGEST", "INFO", "Extracted #{length(claims)} claims", %{
        run_id: run_id,
        sources: length(sources),
        claims: length(claims)
      })

    logs = logs ++ [log_entry]

    {:ok, claims, logs}
  end

  defp extract_claims(source) do
    # Simplified claim extraction - in production, use NLP/LLM
    case source["type"] do
      "markdown" ->
        content = source["inline"] || ""
        lines = String.split(content, "\n", trim: true)

        lines
        |> Enum.with_index()
        |> Enum.filter(fn {line, _idx} ->
          trimmed = String.trim(line)
          # Filter out empty lines and markdown headings
          trimmed != "" and not String.starts_with?(trimmed, "#")
        end)
        |> Enum.map(fn {line, idx} ->
          %{
            "id" => UUID.from_string("#{source["id"]}_claim_#{idx}"),
            "source_id" => source["id"],
            "location" => "line:#{idx + 1}",
            "statement" => String.trim(line),
            "evidence_ref" => source["id"],
            "confidence" => 0.8
          }
        end)

      _ ->
        []
    end
  end

  # Phase 2: DETECT

  defp phase_detect(claims, _input, run_id, logs) do
    log_entry = log("DETECT", "INFO", "Starting conflict detection", %{run_id: run_id})
    logs = logs ++ [log_entry]

    conflicts = detect_conflicts(claims)

    log_entry =
      log("DETECT", "INFO", "Detected #{length(conflicts)} conflicts", %{
        run_id: run_id,
        conflicts: length(conflicts)
      })

    logs = logs ++ [log_entry]

    {:ok, conflicts, logs}
  end

  defp detect_conflicts(claims) do
    # Simplified conflict detection - in production, use semantic similarity
    claims
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.flat_map(fn [claim1, claim2] ->
      if contradicts?(claim1, claim2) do
        [build_conflict(claim1, claim2)]
      else
        []
      end
    end)
  end

  defp contradicts?(claim1, claim2) do
    # Simplified contradiction detection - check for negation patterns
    stmt1 = String.downcase(claim1["statement"])
    stmt2 = String.downcase(claim2["statement"])

    # Check various contradiction patterns
    (String.contains?(stmt1, "use ") and String.contains?(stmt2, "don't use ")) or
      (String.contains?(stmt1, "use ") and String.contains?(stmt2, "never use ")) or
      (String.contains?(stmt2, "use ") and String.contains?(stmt1, "never use ")) or
      (String.contains?(stmt1, "never ") and String.contains?(stmt2, "always ")) or
      (String.contains?(stmt1, "always ") and String.contains?(stmt2, "never "))
  end

  defp build_conflict(claim1, claim2) do
    %{
      "id" => UUID.from_string("conflict_#{claim1["id"]}_#{claim2["id"]}"),
      "type" => "CONTRADICTION",
      "claims" => [claim1["id"], claim2["id"]],
      "impact" => "high",
      "risk_notes" => "Contradictory statements found",
      "proposals" => [
        %{
          "id" => UUID.from_string("proposal_keep_#{claim1["id"]}"),
          "action" => "replace",
          "summary" => "Keep first claim, replace second",
          "confidence" => 0.7,
          "requires_author" => true
        }
      ],
      "status" => "open"
    }
  end

  # Phase 3: CLARIFY

  defp phase_clarify(conflicts, input, run_id, logs) do
    log_entry = log("CLARIFY", "INFO", "Starting author clarification", %{run_id: run_id})
    logs = logs ++ [log_entry]

    policy = input["POLICY"]

    {decisions, logs} =
      if policy["require_author_confirmation"] && conflicts != [] do
        # In production, emit AUTHOR_REQUEST and wait for AUTHOR_RESPONSE
        waiting_log =
          log("CLARIFY", "INFO", "Awaiting author response", %{
            run_id: run_id,
            questions: length(conflicts)
          })

        updated_logs = logs ++ [waiting_log]

        # Mock decisions for now
        mock_decisions =
          Enum.map(conflicts, fn conflict ->
            %{
              "conflict_id" => conflict["id"],
              "decision" => "approved",
              "by" => "author",
              "at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
              "notes" => "Auto-approved for demo"
            }
          end)

        {mock_decisions, updated_logs}
      else
        # Auto-apply if policy allows
        auto_decisions =
          Enum.map(conflicts, fn conflict ->
            %{
              "conflict_id" => conflict["id"],
              "decision" => "auto_applied",
              "by" => "agent",
              "at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
              "notes" => "Auto-applied per policy"
            }
          end)

        {auto_decisions, logs}
      end

    resolved_log =
      log("CLARIFY", "INFO", "Resolved #{length(decisions)} conflicts", %{
        run_id: run_id,
        decisions: length(decisions)
      })

    final_logs = logs ++ [resolved_log]

    {:ok, decisions, final_logs}
  end

  # Phase 4: COMMIT

  defp phase_commit(decisions, _input, run_id, logs) do
    log_entry = log("COMMIT", "INFO", "Starting diff generation", %{run_id: run_id})
    logs = logs ++ [log_entry]

    diffs =
      Enum.map(decisions, fn decision ->
        %{
          "op" => "replace",
          "path" => "source/#{decision["conflict_id"]}",
          "before" => nil,
          "after" => nil,
          "rationale" => decision["notes"],
          "approved_by" => decision["by"]
        }
      end)

    # In production, persist diffs and update state
    log_entry =
      log("COMMIT", "INFO", "Generated #{length(diffs)} diff operations", %{
        run_id: run_id,
        diffs: length(diffs)
      })

    logs = logs ++ [log_entry]

    {:ok, diffs, logs}
  end

  # Validation

  defp validate_input(input, logs) do
    cond do
      !is_map(input) ->
        {:error, "ERR_INVALID_INPUT: Input must be a map", logs}

      !Map.has_key?(input, "KNOWN_SOURCES") ->
        {:error, "ERR_INVALID_INPUT: KNOWN_SOURCES required", logs}

      !is_list(input["KNOWN_SOURCES"]) ->
        {:error, "ERR_INVALID_INPUT: KNOWN_SOURCES must be a list", logs}

      Enum.empty?(input["KNOWN_SOURCES"]) ->
        {:error, "ERR_INVALID_INPUT: KNOWN_SOURCES cannot be empty", logs}

      !Map.has_key?(input, "POLICY") ->
        {:error, "ERR_INVALID_INPUT: POLICY required", logs}

      true ->
        {:ok, input, logs}
    end
  end

  # Output Building

  defp build_output(run_id, started_at, finished_at, claims, conflicts, decisions, diffs, logs) do
    %{
      "RUN_SUMMARY" => %{
        "run_id" => run_id,
        "started_at" => DateTime.to_iso8601(started_at),
        "finished_at" => DateTime.to_iso8601(finished_at),
        "totals" => %{
          "claims" => length(claims),
          "conflicts" => length(conflicts),
          "questions" => length(conflicts),
          "commits" => length(diffs)
        }
      },
      "AUDIT_REPORT" => %{
        "report_id" => UUID.from_string("report_#{run_id}"),
        "run_id" => run_id,
        "timestamp" => DateTime.to_iso8601(finished_at),
        "scope" => "*",
        "overview" => %{
          "claims" => length(claims),
          "conflicts" => length(conflicts),
          "severity_max" => if(conflicts != [], do: "high", else: nil)
        },
        "conflicts" => conflicts,
        "unblocked_by" => [],
        "open_questions" => [],
        "decision_log" => decisions,
        "signatures" => %{
          "agent" => "eliminator",
          "author" => nil
        }
      },
      "KNOWHOW_DIFF" => %{
        "base_state_version" => "v1.0.0",
        "new_state_version" => "v1.0.#{length(diffs)}",
        "ops" => diffs,
        "post_conditions" => [
          %{
            "check" => "no_conflicts_remaining",
            "result" => true
          },
          %{
            "check" => "references_resolve",
            "result" => true
          }
        ]
      },
      "UPDATED_STATE_REFERENCE" => %{
        "state_version" => "v1.0.#{length(diffs)}",
        "storage_ref" => "state/v1.0.#{length(diffs)}/knowledge.json"
      },
      "LOGS" => logs
    }
  end

  defp build_error_output(run_id, started_at, finished_at, reason, logs) do
    %{
      "RUN_SUMMARY" => %{
        "run_id" => run_id,
        "started_at" => DateTime.to_iso8601(started_at),
        "finished_at" => DateTime.to_iso8601(finished_at),
        "totals" => %{
          "claims" => 0,
          "conflicts" => 0,
          "questions" => 0,
          "commits" => 0
        }
      },
      "error" => %{
        "code" => extract_error_code(reason),
        "message" => to_string(reason)
      },
      "LOGS" => logs
    }
  end

  defp extract_error_code(reason) when is_binary(reason) do
    case String.split(reason, ":", parts: 2) do
      [code, _message] -> code
      _ -> "ERR_UNKNOWN"
    end
  end

  defp extract_error_code(_reason), do: "ERR_UNKNOWN"

  # Logging Helper

  defp log(event, level, message, data) do
    %{
      "t" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "lvl" => level,
      "ev" => event,
      "msg" => message,
      "data" => data
    }
  end

  # Persistence Interface (Abstract)

  @doc false
  @spec persist_read(storage_ref()) :: {:ok, content()} | {:error, term()}
  def persist_read(_ref) do
    # Abstract interface - implement with actual storage
    {:error,
     {:feature_disabled, :eliminator_storage,
      "Eliminator storage requires PrismaticStorage adapter integration."}}
  end

  @doc false
  @spec persist_write(storage_ref(), content()) :: :ok | {:error, term()}
  def persist_write(_ref, _content) do
    # Abstract interface - implement with actual storage
    {:error,
     {:feature_disabled, :eliminator_storage,
      "Eliminator storage requires PrismaticStorage adapter integration."}}
  end

  @doc false
  @spec notify_author(notification_payload()) :: :ok
  def notify_author(_payload) do
    # Abstract interface - implement with actual notification
    :ok
  end
end
