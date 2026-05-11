defmodule PrismaticIssueIntel.Correlation do
  @moduledoc """
  Heuristic correlation analyzer linking issues to downstream outcomes (Phase 5).

  ## 🇨🇿 Shrnutí

  Heuristický analyzátor, který spojuje issue artefakty s následnými
  událostmi v dodavatelském řetězci — implementace, regrese, rollbacky,
  produkční incidenty. Nepoužívá strojové učení; využívá pravidlovou
  logiku nad záznamy `Feedback` a metadaty issue (NMND compliance —
  žádné vymyšlené ML claims).

  ## English (technical body)

  Pure-function heuristics over `PrismaticIssueIntel.Feedback` records.
  Each correlator returns `correlation_result()`:

      %{correlations: [map()], confidence: 0.0..1.0, recommendations: [String.t()]}

  `confidence` is rule-based, not learned. Returned value is always
  reproducible given identical feedback state.

  ## Functions

    * `correlate_implementation_success/2` — score issue↔execution outcome
    * `correlate_regression/2` — link regression failure back to originating issue
    * `correlate_rollback/2` — link production rollback to issue
    * `suggest_improvements/1` — synthesize feedback aggregate into recommendations

  ## NMND compliance

  No ML, no model artifacts, no "training data". All logic is grep-able
  and unit-testable rule sets.
  """

  alias PrismaticIssueIntel.Feedback

  @typedoc "Execution outcome shape passed to `correlate_implementation_success/2`."
  @type execution_result :: %{
          optional(:passed_tests) => non_neg_integer(),
          optional(:failed_tests) => non_neg_integer(),
          optional(:duration_ms) => non_neg_integer(),
          optional(:commit_sha) => String.t(),
          optional(:status) => :success | :failure | :flaky,
          optional(any()) => any()
        }

  @typedoc "Regression test failure shape."
  @type regression_failure :: %{
          required(:test_name) => String.t(),
          optional(:failure_message) => String.t(),
          optional(:commit_sha) => String.t(),
          optional(any()) => any()
        }

  @typedoc "Rollback event shape."
  @type rollback_event :: %{
          required(:rollback_sha) => String.t(),
          optional(:reason) => String.t(),
          optional(:triggered_by) => :human | :auto | :alert,
          optional(any()) => any()
        }

  @typedoc "Common return shape for all correlators."
  @type correlation_result :: %{
          correlations: [map()],
          confidence: float(),
          recommendations: [String.t()]
        }

  # Confidence base values (rule-based, calibrated by hand)
  @confidence_no_signal 0.0
  @confidence_weak 0.3
  @confidence_moderate 0.6
  @confidence_strong 0.85
  @confidence_high 0.95

  @doc """
  Correlate an issue with an implementation execution result.

  Rule logic:

    * `status == :success` + no high/critical feedback → strong positive correlation
    * `status == :failure` with `failed_tests > 0` → record `:implementation_outcome`
      feedback automatically and return weak correlation
    * Tests `:flaky` → moderate confidence; recommend test stabilization
  """
  @spec correlate_implementation_success(String.t(), execution_result()) :: correlation_result()
  def correlate_implementation_success(issue_id, %{} = result) when is_binary(issue_id) do
    feedback_agg = Feedback.aggregate(issue_id)
    status = Map.get(result, :status, :unknown)

    correlations =
      [
        %{
          kind: :execution_status,
          value: status,
          passed_tests: Map.get(result, :passed_tests, 0),
          failed_tests: Map.get(result, :failed_tests, 0),
          commit_sha: Map.get(result, :commit_sha)
        }
      ] ++ feedback_correlation_entries(feedback_agg)

    {confidence, recommendations} =
      case status do
        :success ->
          if feedback_agg.highest_severity in [:high, :critical] do
            {@confidence_moderate,
             [
               "Implementation passed but reviewers flagged high/critical concerns — re-review before close"
             ]}
          else
            {@confidence_strong,
             ["Implementation success aligns with issue scope — safe to close"]}
          end

        :failure ->
          maybe_record_failure_feedback(issue_id, result)

          {@confidence_weak,
           [
             "Implementation failed — review test_plan completeness",
             "Check blast_radius for under-estimation",
             "Consider adding to historical_context for next iteration"
           ]}

        :flaky ->
          {@confidence_moderate,
           [
             "Flaky tests detected — stabilize before claiming fix",
             "Add deterministic seeds or mock time/network if applicable"
           ]}

        _ ->
          {@confidence_no_signal, ["Status #{inspect(status)} unrecognized — no recommendation"]}
      end

    %{
      correlations: correlations,
      confidence: confidence,
      recommendations: recommendations
    }
  end

  @doc """
  Correlate a regression test failure with the originating issue.

  Records a `:regression` feedback entry automatically (severity `:high`)
  and returns correlations + recommendations.
  """
  @spec correlate_regression(String.t(), regression_failure()) :: correlation_result()
  def correlate_regression(issue_id, %{test_name: test_name} = failure)
      when is_binary(issue_id) and is_binary(test_name) do
    {:ok, _} =
      Feedback.new(issue_id, :regression,
        severity: :high,
        evidence: failure,
        reporter: :ci,
        suggestion: "Strengthen regression_guarantee in test_plan"
      )
      |> Feedback.record()

    feedback_agg = Feedback.aggregate(issue_id)
    recurrence_count = count_records_of_type(issue_id, :regression)

    confidence =
      cond do
        recurrence_count >= 3 -> @confidence_high
        recurrence_count == 2 -> @confidence_strong
        recurrence_count == 1 -> @confidence_moderate
        true -> @confidence_weak
      end

    recommendations =
      [
        "Regression count: #{recurrence_count} — elevate issue lifecycle to `:recurring` or `:systemic`",
        "Review test: `#{test_name}` for gaps in invariant coverage"
      ] ++
        if recurrence_count >= 2 do
          ["Consider architectural refactor — recurring regressions signal design fragility"]
        else
          []
        end

    %{
      correlations: [
        %{kind: :regression, test_name: test_name, recurrence_count: recurrence_count}
        | feedback_correlation_entries(feedback_agg)
      ],
      confidence: confidence,
      recommendations: recommendations
    }
  end

  @doc """
  Correlate a production rollback event with the issue.

  Records a `:rollback` feedback entry (severity `:critical`) automatically.
  """
  @spec correlate_rollback(String.t(), rollback_event()) :: correlation_result()
  def correlate_rollback(issue_id, %{rollback_sha: rollback_sha} = event)
      when is_binary(issue_id) and is_binary(rollback_sha) do
    {:ok, _} =
      Feedback.new(issue_id, :rollback,
        severity: :critical,
        evidence: event,
        reporter: :runtime,
        suggestion:
          "Issue caused production rollback — add to recovery_playbook for next iteration"
      )
      |> Feedback.record()

    feedback_agg = Feedback.aggregate(issue_id)
    triggered_by = Map.get(event, :triggered_by, :unknown)

    confidence =
      case triggered_by do
        :alert -> @confidence_high
        :auto -> @confidence_strong
        :human -> @confidence_strong
        _ -> @confidence_moderate
      end

    recommendations = [
      "Rollback recorded — review autonomous_execution.requires_production_validation flag",
      "Strengthen runtime_state matrix (cold_startup/missing_config) for blast_radius prevention",
      "Add to historical_context.related_fixes for future similar issues"
    ]

    %{
      correlations: [
        %{kind: :rollback, rollback_sha: rollback_sha, triggered_by: triggered_by}
        | feedback_correlation_entries(feedback_agg)
      ],
      confidence: confidence,
      recommendations: recommendations
    }
  end

  @doc """
  Synthesize feedback aggregate into actionable improvement suggestions.

  Returns rule-based suggestions ordered by severity; returns
  `{:ok, %{...}}` even when no feedback exists (empty recommendations).
  """
  @spec suggest_improvements(String.t()) :: correlation_result()
  def suggest_improvements(issue_id) when is_binary(issue_id) do
    feedback_agg = Feedback.aggregate(issue_id)

    recommendations =
      []
      |> add_recommendations_for_type(feedback_agg, :ai_confusion, [
        "AI agents misinterpreted issue body — improve description.what/why precision",
        "Add explicit_non_goals entries to clarify scope"
      ])
      |> add_recommendations_for_type(feedback_agg, :missing_context, [
        "Issue lacked context — link more ADRs/docs/commits via affected_modules",
        "Run LinkResolver.resolve/2 against richer affected_modules list"
      ])
      |> add_recommendations_for_type(feedback_agg, :rollback, [
        "Rollback feedback present — strengthen runtime_state matrix + recovery_playbook"
      ])
      |> add_recommendations_for_type(feedback_agg, :regression, [
        "Regression feedback present — escalate lifecycle and add test_plan invariants"
      ])
      |> add_recommendations_for_type(feedback_agg, :merge_conflict, [
        "Merge conflict feedback present — review coordination.recommended_isolation"
      ])
      |> Enum.reverse()

    confidence =
      if feedback_agg.feedback_count == 0 do
        @confidence_no_signal
      else
        # Higher feedback counts give higher confidence in the diagnosis
        min(@confidence_no_signal + feedback_agg.feedback_count * 0.15, @confidence_high)
      end

    %{
      correlations: feedback_correlation_entries(feedback_agg),
      confidence: confidence,
      recommendations: recommendations
    }
  end

  # ── Internal helpers ──────────────────────────────────────────────

  @spec feedback_correlation_entries(map()) :: [map()]
  defp feedback_correlation_entries(%{feedback_count: 0}), do: []

  defp feedback_correlation_entries(%{
         feedback_count: count,
         types: types,
         highest_severity: hi,
         severity_distribution: dist
       }) do
    [
      %{
        kind: :feedback_summary,
        count: count,
        types: types,
        highest_severity: hi,
        severity_distribution: dist
      }
    ]
  end

  @spec count_records_of_type(String.t(), atom()) :: non_neg_integer()
  defp count_records_of_type(issue_id, type) do
    issue_id
    |> Feedback.list()
    |> Enum.count(fn fb -> fb.feedback_type == type end)
  end

  @spec add_recommendations_for_type([String.t()], map(), atom(), [String.t()]) :: [String.t()]
  defp add_recommendations_for_type(acc, %{types: types}, type, recs) do
    if type in types do
      Enum.reduce(recs, acc, fn r, inner -> [r | inner] end)
    else
      acc
    end
  end

  @spec maybe_record_failure_feedback(String.t(), execution_result()) :: :ok
  defp maybe_record_failure_feedback(issue_id, result) do
    case Map.get(result, :failed_tests, 0) do
      n when is_integer(n) and n > 0 ->
        {:ok, _} =
          Feedback.new(issue_id, :implementation_outcome,
            severity: :high,
            evidence: result,
            reporter: :ci,
            suggestion: "Implementation failed — re-scope or split issue"
          )
          |> Feedback.record()

        :ok

      _ ->
        :ok
    end
  end
end
