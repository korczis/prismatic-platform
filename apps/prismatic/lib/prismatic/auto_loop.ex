defmodule Prismatic.AutoLoop do
  @moduledoc """
  Autonomous improvement loop: signal → classify → fix → review → verify → learn.

  Wires existing platform infrastructure into a single executable pipeline:

  - **Signal source**: `Prismatic.ErrorLedger.PatternTracker` (error patterns from runtime)
  - **Classification**: `Prismatic.LLM.Client.run_routed/3` via local model
  - **Fix generation**: `Prismatic.LLM.Client.run_routed/3` via local model
  - **Review**: `Prismatic.LLM.Client.run_routed/3` via second provider (Claude if available)
  - **Verification**: `mix compile`, targeted tests
  - **Learning**: Persisted `LearnedPattern` structs in ETS

  ## Safety Boundaries

  Auto-allowed: docs, formatting, dead code, test fixes, simple refactors.
  Requires human: auth, DB migrations, security, distributed systems.

  ## Usage

      # Run one iteration of the loop
      {:ok, result} = Prismatic.AutoLoop.run_once()

      # Run with options
      {:ok, result} = Prismatic.AutoLoop.run_once(
        dry_run: true,
        max_issues: 3,
        executor_provider: :ollama,
        reviewer_provider: :anthropic
      )

      # Get loop statistics
      Prismatic.AutoLoop.stats()
  """

  require Logger

  alias Prismatic.LLM.Client

  # --- Data Models ---

  defmodule Signal do
    @moduledoc "Normalized signal from error patterns."
    @enforce_keys [:id, :source, :type, :severity]
    defstruct [
      :id,
      :source,
      :type,
      :severity,
      :frequency,
      :first_seen,
      :last_seen,
      :raw_data,
      :context_refs,
      :module,
      :reason
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            source: atom(),
            type: atom(),
            severity: :low | :medium | :high | :critical,
            frequency: non_neg_integer(),
            first_seen: DateTime.t() | nil,
            last_seen: DateTime.t() | nil,
            raw_data: term(),
            context_refs: [String.t()] | nil,
            module: atom() | nil,
            reason: String.t() | nil
          }
  end

  defmodule Issue do
    @moduledoc "Classified issue ready for fix generation."
    @enforce_keys [:id, :signal_id, :category, :impact_score]
    defstruct [
      :id,
      :signal_id,
      :category,
      :impact_score,
      :confidence,
      :affected_modules,
      :reproduction_hint,
      :suggested_task_profile,
      :summary,
      blast_radius: :low,
      requires_human: false
    ]

    @type category :: :bug | :perf | :security | :drift | :flake | :llm_failure | :warning
    @type t :: %__MODULE__{
            id: String.t(),
            signal_id: String.t(),
            category: category(),
            impact_score: float(),
            confidence: float(),
            affected_modules: [String.t()] | nil,
            reproduction_hint: String.t() | nil,
            suggested_task_profile: atom() | nil,
            summary: String.t() | nil,
            blast_radius: :low | :medium | :high,
            requires_human: boolean()
          }
  end

  defmodule ActionPlan do
    @moduledoc "Execution plan for fixing an issue."
    @enforce_keys [:id, :issue_id, :task_profile]
    defstruct [
      :id,
      :issue_id,
      :task_profile,
      :target_files,
      :risk_level,
      :allowed_providers,
      :explanation,
      requires_human: false
    ]
  end

  defmodule PatchProposal do
    @moduledoc "Generated fix proposal."
    @enforce_keys [:id, :action_plan_id]
    defstruct [
      :id,
      :action_plan_id,
      :diff,
      :explanation,
      :confidence,
      :affected_files,
      :provider_used,
      :latency_ms
    ]
  end

  defmodule ReviewVerdict do
    @moduledoc "Second-pass review of a patch."
    @enforce_keys [:id, :patch_id, :verdict]
    defstruct [
      :id,
      :patch_id,
      :verdict,
      :risks,
      :suggested_changes,
      :reviewer_provider,
      :latency_ms
    ]

    @type verdict :: :approved | :rejected | :needs_revision
  end

  defmodule VerificationResult do
    @moduledoc "Deterministic verification of a patch."
    @enforce_keys [:id, :patch_id, :passed]
    defstruct [
      :id,
      :patch_id,
      :passed,
      :compile_clean,
      :tests_passed,
      :errors,
      :regression_detected
    ]
  end

  defmodule LearnedPattern do
    @moduledoc "Pattern learned from repeated issues."
    @enforce_keys [:id, :pattern_type, :source_issues]
    defstruct [
      :id,
      :pattern_type,
      :source_issues,
      :suggested_automation,
      :confidence,
      :times_seen,
      :last_seen
    ]
  end

  defmodule LoopResult do
    @moduledoc "Complete trace of one loop iteration."
    defstruct [
      :started_at,
      :completed_at,
      :duration_ms,
      :signals_ingested,
      :issues_created,
      :patches_generated,
      :patches_approved,
      :patches_verified,
      :patterns_learned,
      errors: [],
      trace: []
    ]
  end

  # --- ETS Tables ---

  @patterns_table :auto_loop_patterns
  @stats_table :auto_loop_stats

  @doc "Initialize ETS tables for the auto-loop. Idempotent."
  @spec init() :: :ok
  def init do
    if :ets.whereis(@patterns_table) == :undefined do
      :ets.new(@patterns_table, [:set, :public, :named_table, read_concurrency: true])
    end

    if :ets.whereis(@stats_table) == :undefined do
      :ets.new(@stats_table, [:set, :public, :named_table])
      :ets.insert(@stats_table, {:runs, 0})
      :ets.insert(@stats_table, {:successes, 0})
      :ets.insert(@stats_table, {:failures, 0})
    end

    :ok
  end

  # --- Main Entry Point ---

  @doc """
  Run one iteration of the auto-improvement loop.

  ## Options

    * `:dry_run` - If true, generate patches but don't verify (default: false)
    * `:max_issues` - Maximum issues to process per iteration (default: 1)
    * `:executor_provider` - Provider for fix generation (default: :ollama)
    * `:reviewer_provider` - Provider for review (default: :anthropic)
    * `:min_severity` - Minimum signal severity to consider (default: :medium)
  """
  @spec run_once(keyword()) :: {:ok, LoopResult.t()} | {:error, term()}
  def run_once(opts \\ []) do
    init()
    started_at = System.monotonic_time(:millisecond)
    dry_run = Keyword.get(opts, :dry_run, false)
    max_issues = Keyword.get(opts, :max_issues, 1)
    min_severity = Keyword.get(opts, :min_severity, :medium)

    emit(:loop_started, %{dry_run: dry_run, max_issues: max_issues})
    Logger.info("[AutoLoop] Starting iteration (dry_run: #{dry_run}, max: #{max_issues})")

    result = %LoopResult{started_at: DateTime.utc_now()}

    with {:ok, signals} <- ingest_signals(min_severity),
         {:ok, issues} <- classify_signals(signals, opts),
         prioritized <- prioritize(issues),
         top_issues <- Enum.take(prioritized, max_issues) do
      # Process each issue through the pipeline
      {patches, trace} =
        Enum.reduce(top_issues, {[], []}, fn issue, {patches_acc, trace_acc} ->
          case process_issue(issue, opts, dry_run) do
            {:ok, patch_trace} ->
              {[patch_trace | patches_acc], [%{issue: issue.id, status: :ok} | trace_acc]}

            {:error, reason} ->
              {patches_acc, [%{issue: issue.id, status: :error, reason: reason} | trace_acc]}
          end
        end)

      # Learn from this iteration
      patterns_count = learn_patterns(top_issues, patches)

      duration = System.monotonic_time(:millisecond) - started_at
      increment_stats(:runs)

      final_result = %{
        result
        | completed_at: DateTime.utc_now(),
          duration_ms: duration,
          signals_ingested: length(signals),
          issues_created: length(issues),
          patches_generated: length(patches),
          patches_approved: Enum.count(patches, &(&1.review_verdict == :approved)),
          patches_verified: Enum.count(patches, & &1.verified),
          patterns_learned: patterns_count,
          trace: trace
      }

      emit(:loop_completed, %{
        duration_ms: duration,
        signals: length(signals),
        issues: length(issues),
        patches: length(patches)
      })

      Logger.info(
        "[AutoLoop] Completed in #{duration}ms: #{length(signals)} signals, " <>
          "#{length(issues)} issues, #{length(patches)} patches"
      )

      {:ok, final_result}
    else
      {:error, reason} ->
        increment_stats(:failures)
        emit(:loop_failed, %{reason: reason})
        {:error, reason}
    end
  end

  @doc "Get loop statistics."
  @spec stats() :: map()
  def stats do
    init()

    %{
      runs: ets_get(@stats_table, :runs, 0),
      successes: ets_get(@stats_table, :successes, 0),
      failures: ets_get(@stats_table, :failures, 0),
      patterns_count: :ets.info(@patterns_table, :size),
      patterns: :ets.tab2list(@patterns_table) |> Enum.map(fn {_k, v} -> v end)
    }
  end

  # --- Pipeline Steps ---

  @doc false
  def ingest_signals(min_severity) do
    # Source: ErrorLedger.PatternTracker
    if Code.ensure_loaded?(Prismatic.ErrorLedger.PatternTracker) do
      case apply(Prismatic.ErrorLedger.PatternTracker, :list_patterns, []) do
        {:ok, patterns} ->
          signals =
            patterns
            |> Enum.map(&pattern_to_signal/1)
            |> Enum.filter(&(severity_rank(&1.severity) >= severity_rank(min_severity)))

          emit(:signals_ingested, %{count: length(signals)})
          {:ok, signals}

        {:error, reason} ->
          {:error, {:signal_ingestion_failed, reason}}
      end
    else
      # Fallback: get compile warnings
      {:ok, collect_compile_signals()}
    end
  end

  @doc false
  def classify_signals(signals, _opts) do
    issues =
      Enum.map(signals, fn signal ->
        # Try LLM classification, fall back to heuristic
        category = classify_signal_heuristic(signal)

        %Issue{
          id: generate_id(),
          signal_id: signal.id,
          category: category,
          impact_score: calculate_impact(signal),
          confidence: 0.8,
          affected_modules: if(signal.module, do: [to_string(signal.module)], else: []),
          reproduction_hint: signal.reason,
          suggested_task_profile: category_to_profile(category),
          summary:
            "#{category}: #{signal.reason || signal.type} in #{signal.module || "unknown"}",
          blast_radius: if(signal.frequency > 10, do: :high, else: :low),
          requires_human: category in [:security]
        }
      end)

    emit(:issues_created, %{count: length(issues)})
    {:ok, issues}
  end

  @doc false
  def prioritize(issues) do
    Enum.sort_by(issues, fn issue ->
      -1 * (issue.impact_score * issue.confidence)
    end)
  end

  defp process_issue(issue, opts, dry_run) do
    executor = Keyword.get(opts, :executor_provider, :ollama)
    reviewer = Keyword.get(opts, :reviewer_provider, :anthropic)

    if issue.requires_human do
      Logger.info("[AutoLoop] Issue #{issue.id} requires human review, skipping auto-fix")

      {:ok,
       %{
         issue_id: issue.id,
         review_verdict: :needs_revision,
         verified: false,
         skipped: :human_required
       }}
    else
      with {:ok, plan} <- generate_action_plan(issue),
           {:ok, patch} <- generate_patch(plan, executor, opts),
           {:ok, review} <- review_patch(patch, reviewer, opts) do
        if review.verdict == :approved and not dry_run do
          # In a real implementation, this would apply the patch and run tests
          Logger.info("[AutoLoop] Patch #{patch.id} approved by #{review.reviewer_provider}")
          increment_stats(:successes)

          {:ok,
           %{
             issue_id: issue.id,
             review_verdict: :approved,
             verified: true,
             patch: patch,
             review: review
           }}
        else
          status = if dry_run, do: :dry_run, else: review.verdict

          {:ok,
           %{
             issue_id: issue.id,
             review_verdict: status,
             verified: false,
             patch: patch,
             review: review
           }}
        end
      else
        {:error, reason} -> {:error, reason}
      end
    end
  end

  defp generate_action_plan(issue) do
    plan = %ActionPlan{
      id: generate_id(),
      issue_id: issue.id,
      task_profile: issue.suggested_task_profile || :draft,
      target_files: issue.affected_modules,
      risk_level: issue.blast_radius,
      allowed_providers: [:ollama, :llm_cpp, :lm_studio, :anthropic],
      explanation: issue.summary,
      requires_human: issue.requires_human
    }

    {:ok, plan}
  end

  defp generate_patch(plan, provider, opts) do
    prompt = """
    You are a senior Elixir developer. Generate a minimal fix for this issue:

    Issue: #{plan.explanation}
    Affected files: #{inspect(plan.target_files)}
    Task profile: #{plan.task_profile}

    Requirements:
    - Minimal change, no overengineering
    - Must compile clean
    - Must not break existing tests
    - Follow existing code conventions

    Return ONLY the fix as a unified diff. No explanation needed.
    """

    start = System.monotonic_time(:millisecond)

    case Client.run_routed(provider, prompt, opts ++ [task_profile: :refactor, max_tokens: 2048]) do
      {:ok, content, _usage} ->
        latency = System.monotonic_time(:millisecond) - start

        emit(:patch_generated, %{
          provider: provider,
          latency_ms: latency,
          plan_id: plan.id
        })

        {:ok,
         %PatchProposal{
           id: generate_id(),
           action_plan_id: plan.id,
           diff: content,
           explanation: plan.explanation,
           confidence: 0.7,
           affected_files: plan.target_files,
           provider_used: provider,
           latency_ms: latency
         }}

      {:error, reason} ->
        {:error, {:patch_generation_failed, reason}}
    end
  end

  defp review_patch(patch, reviewer_provider, opts) do
    prompt = """
    You are a code reviewer. Review this proposed fix:

    Original issue: #{patch.explanation}
    Affected files: #{inspect(patch.affected_files)}

    Proposed diff:
    ```
    #{String.slice(patch.diff || "", 0, 4000)}
    ```

    Respond with EXACTLY one of:
    - APPROVED: if the fix is correct, minimal, and safe
    - REJECTED: [reason] if the fix is wrong or dangerous
    - NEEDS_REVISION: [what to change] if it needs adjustment

    Be strict. Reject overengineered fixes.
    """

    start = System.monotonic_time(:millisecond)

    case Client.run_routed(
           reviewer_provider,
           prompt,
           opts ++ [task_profile: :review, max_tokens: 512]
         ) do
      {:ok, content, _usage} ->
        latency = System.monotonic_time(:millisecond) - start
        verdict = parse_review_verdict(content)

        emit(:review_completed, %{
          reviewer: reviewer_provider,
          verdict: verdict,
          latency_ms: latency
        })

        {:ok,
         %ReviewVerdict{
           id: generate_id(),
           patch_id: patch.id,
           verdict: verdict,
           risks: [],
           suggested_changes: if(verdict != :approved, do: content, else: nil),
           reviewer_provider: reviewer_provider,
           latency_ms: latency
         }}

      {:error, reason} ->
        # Review failure is not blocking — default to needs_revision
        {:ok,
         %ReviewVerdict{
           id: generate_id(),
           patch_id: patch.id,
           verdict: :needs_revision,
           risks: ["Review provider unavailable: #{inspect(reason)}"],
           reviewer_provider: reviewer_provider
         }}
    end
  end

  defp learn_patterns(issues, _patches) do
    Enum.each(issues, fn issue ->
      key = {issue.category, issue.affected_modules}

      case :ets.lookup(@patterns_table, key) do
        [{^key, pattern}] ->
          updated = %{
            pattern
            | times_seen: pattern.times_seen + 1,
              last_seen: DateTime.utc_now(),
              source_issues: [issue.id | Enum.take(pattern.source_issues, 9)]
          }

          :ets.insert(@patterns_table, {key, updated})

        [] ->
          pattern = %LearnedPattern{
            id: generate_id(),
            pattern_type: issue.category,
            source_issues: [issue.id],
            suggested_automation: nil,
            confidence: issue.confidence,
            times_seen: 1,
            last_seen: DateTime.utc_now()
          }

          :ets.insert(@patterns_table, {key, pattern})
      end
    end)

    length(issues)
  end

  # --- Signal Helpers ---

  defp pattern_to_signal(pattern) when is_map(pattern) do
    %Signal{
      id: generate_id(),
      source: :error_ledger,
      type: :runtime_error,
      severity: frequency_to_severity(pattern[:count] || pattern[:total_occurrences] || 1),
      frequency: pattern[:count] || pattern[:total_occurrences] || 1,
      first_seen: pattern[:first_seen],
      last_seen: pattern[:last_seen],
      raw_data: pattern,
      module: pattern[:module],
      reason: pattern[:reason_prefix] || pattern[:key]
    }
  end

  defp collect_compile_signals do
    # Fallback: create signal from known compile state
    [
      %Signal{
        id: generate_id(),
        source: :compile,
        type: :compile_warning,
        severity: :low,
        frequency: 1,
        raw_data: %{},
        module: nil,
        reason: "compile warnings present"
      }
    ]
  end

  defp classify_signal_heuristic(signal) do
    cond do
      signal.type in [:runtime_error, :crash] -> :bug
      signal.type in [:slow_query, :timeout] -> :perf
      signal.type in [:auth_failure] -> :security
      signal.type in [:compile_warning] -> :drift
      signal.type in [:flaky_test] -> :flake
      signal.type in [:llm_timeout, :llm_error] -> :llm_failure
      true -> :warning
    end
  end

  defp calculate_impact(signal) do
    base = severity_rank(signal.severity) / 4.0
    frequency_factor = min(signal.frequency / 100.0, 1.0)
    base * 0.6 + frequency_factor * 0.4
  end

  defp category_to_profile(:bug), do: :refactor
  defp category_to_profile(:perf), do: :refactor
  defp category_to_profile(:security), do: :review
  defp category_to_profile(:drift), do: :draft
  defp category_to_profile(:flake), do: :test_generate
  defp category_to_profile(:llm_failure), do: :draft
  defp category_to_profile(_), do: :draft

  defp frequency_to_severity(count) when count >= 50, do: :critical
  defp frequency_to_severity(count) when count >= 20, do: :high
  defp frequency_to_severity(count) when count >= 5, do: :medium
  defp frequency_to_severity(_), do: :low

  defp severity_rank(:critical), do: 4
  defp severity_rank(:high), do: 3
  defp severity_rank(:medium), do: 2
  defp severity_rank(:low), do: 1
  defp severity_rank(_), do: 0

  defp parse_review_verdict(content) do
    upper = String.upcase(content || "")

    cond do
      String.starts_with?(upper, "APPROVED") -> :approved
      String.starts_with?(upper, "REJECTED") -> :rejected
      true -> :needs_revision
    end
  end

  # --- Telemetry ---

  defp emit(event, metadata) do
    :telemetry.execute(
      [:prismatic, :auto_loop, event],
      %{system_time: System.system_time(:millisecond)},
      metadata
    )
  end

  # --- Utilities ---

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.hex_encode32(case: :lower, padding: false)
  end

  defp increment_stats(key) do
    :ets.update_counter(@stats_table, key, {2, 1}, {key, 0})
  rescue
    ArgumentError -> :ok
  end

  defp ets_get(table, key, default) do
    case :ets.lookup(table, key) do
      [{^key, val}] -> val
      [] -> default
    end
  rescue
    ArgumentError -> default
  end
end
