defmodule PrismaticIssueIntel.Validator do
  @moduledoc """
  Composes per-sub-schema validators into a single validation pass over an
  `Issue` struct.

  Phase 3.C scope:

    * Aggregates Confidence + BlastRadius + RuntimeState + Recovery +
      Pattern + Coordination validation results
    * Adds top-level checks (mandatory fields per severity, NMND markers)
    * Returns `{:ok, issue}` or `{:error, [violation()]}` (advisory in
      Phase 3.C; opt-in BLOCKING in Phase 3.D via `--strict` flag)

  Phase 3.D will add:

    * 0-100 quality scoring (10 dimensions × weights per validation-and-scoring.md)
    * `--strict`, `--explain-score`, `--fail-under N` flag handling
    * IINTEL pillar registration

  ## Public API

      {:ok, %Issue{}} = Validator.validate(issue)
      {:error, [violation()]} = Validator.validate(invalid_issue)

  ## Violation shape

      %{
        path: :confidence | :blast_radius | :test_plan | ...,
        severity: :error | :warning | :info,
        reason: String.t(),
        pillar: atom() | nil
      }
  """

  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Telemetry

  alias PrismaticIssueIntel.Issue.{
    BlastRadius,
    Confidence,
    Coordination,
    Pattern,
    Recovery,
    RuntimeState
  }

  @typedoc "Validation violation."
  @type violation :: %{
          path: atom(),
          severity: :error | :warning | :info,
          reason: String.t(),
          pillar: atom() | nil
        }

  @doc """
  Validate an Issue.

  Returns `{:ok, issue}` when no `:error`-severity violations are found.
  Returns `{:error, [violation()]}` when one or more `:error` violations
  occur. Warnings + info violations are included for inspection but do not
  cause a `:error` return.

  ## Options

    * `:strict?` (default `false`) — when `true`, treat `:warning` as
      `:error`. Enables Phase 3.D opt-in BLOCKING behavior.
  """
  @spec validate(Issue.t(), keyword()) ::
          {:ok, Issue.t()} | {:error, [violation()]}
  def validate(%Issue{} = issue, opts \\ []) do
    strict? = Keyword.get(opts, :strict?, false)

    violations =
      []
      |> add_top_level_violations(issue)
      |> add_sub_schema_violations(issue)
      |> Enum.reverse()
      |> normalize_severities(strict?)

    error_violations = Enum.filter(violations, &(&1.severity == :error))

    if Keyword.get(opts, :emit_telemetry?, true) do
      Telemetry.emit_validated(issue, violations, strict?: strict?)
    end

    if error_violations == [] do
      {:ok, issue}
    else
      {:error, violations}
    end
  end

  @doc """
  Same as `validate/2` but always returns the violation list (including
  successful runs with `[]`). Useful for advisory contexts where the caller
  wants the structured report regardless of pass/fail.
  """
  @spec violations(Issue.t(), keyword()) :: [violation()]
  def violations(%Issue{} = issue, opts \\ []) do
    case validate(issue, opts) do
      {:ok, _} -> []
      {:error, vs} -> vs
    end
  end

  # ── Top-level checks (mandatory fields per severity) ──────────────

  @spec add_top_level_violations([violation()], Issue.t()) :: [violation()]
  defp add_top_level_violations(acc, %Issue{} = issue) do
    acc
    |> check_title(issue)
    |> check_description(issue)
    |> check_test_plan(issue)
    |> check_recovery_required(issue)
    |> check_runtime_state_required(issue)
    |> check_explicit_non_goals(issue)
    |> check_autonomous_execution(issue)
    |> check_patterns_present(issue)
    |> check_linked_artifacts(issue)
  end

  defp check_title(acc, %Issue{title: title}) when is_binary(title) and byte_size(title) >= 10,
    do: acc

  defp check_title(acc, _),
    do: [
      %{path: :title, severity: :error, reason: "title missing or under 10 chars", pillar: nil}
      | acc
    ]

  defp check_description(acc, %Issue{description: %{what: w, why: y, current_behavior: c}})
       when is_binary(w) and is_binary(y) and is_binary(c) and byte_size(w) >= 10 do
    if byte_size(y) >= 10 and byte_size(c) >= 10 do
      acc
    else
      [
        %{
          path: :description,
          severity: :error,
          reason: "description.why or description.current_behavior under 10 chars",
          pillar: nil
        }
        | acc
      ]
    end
  end

  defp check_description(acc, _),
    do: [
      %{
        path: :description,
        severity: :error,
        reason: "description must include what + why + current_behavior (each ≥10 chars)",
        pillar: nil
      }
      | acc
    ]

  defp check_test_plan(acc, %Issue{
         issue_type: :bug,
         test_plan: %{regression_guarantee: r}
       })
       when is_binary(r) and byte_size(r) >= 20,
       do: acc

  defp check_test_plan(acc, %Issue{issue_type: :bug}),
    do: [
      %{
        path: :test_plan,
        severity: :error,
        reason: "bug fixes MUST include test_plan.regression_guarantee (TACH NON-BYPASSABLE)",
        pillar: :tach
      }
      | acc
    ]

  defp check_test_plan(acc, _), do: acc

  defp check_recovery_required(acc, %Issue{severity: sev, recovery_playbook: nil})
       when sev in [:p0, :p1, :p2],
       do: [
         %{
           path: :recovery_playbook,
           severity: :error,
           reason: "recovery_playbook is mandatory for severity #{sev}",
           pillar: nil
         }
         | acc
       ]

  defp check_recovery_required(acc, _), do: acc

  defp check_runtime_state_required(acc, %Issue{severity: sev, runtime_state: nil})
       when sev in [:p0, :p1, :p2],
       do: [
         %{
           path: :runtime_state,
           severity: :warning,
           reason: "runtime_state recommended for severity #{sev}; auto-deriver may fill",
           pillar: nil
         }
         | acc
       ]

  defp check_runtime_state_required(acc, _), do: acc

  defp check_explicit_non_goals(acc, %Issue{explicit_non_goals: []}),
    do: [
      %{
        path: :explicit_non_goals,
        severity: :warning,
        reason:
          "explicit_non_goals empty — recommended for scope clarity (use [\"none\"] if intentional)",
        pillar: nil
      }
      | acc
    ]

  defp check_explicit_non_goals(acc, _), do: acc

  defp check_autonomous_execution(acc, %Issue{autonomous_execution: nil}),
    do: [
      %{
        path: :autonomous_execution,
        severity: :warning,
        reason: "autonomous_execution constraints recommended (drives AI agent decisions)",
        pillar: :team
      }
      | acc
    ]

  defp check_autonomous_execution(acc, _), do: acc

  defp check_patterns_present(acc, %Issue{patterns: []}),
    do: [
      %{
        path: :patterns,
        severity: :warning,
        reason: "no Pattern entries — at least 1 primary pattern recommended",
        pillar: :nmnd
      }
      | acc
    ]

  defp check_patterns_present(acc, _), do: acc

  defp check_linked_artifacts(acc, %Issue{severity: sev, linked_artifacts: []})
       when sev in [:p0, :p1],
       do: [
         %{
           path: :linked_artifacts,
           severity: :error,
           reason: "linked_artifacts must contain ≥1 entry for severity #{sev}",
           pillar: :docs
         }
         | acc
       ]

  defp check_linked_artifacts(acc, _), do: acc

  # ── Sub-schema delegation ─────────────────────────────────────────

  @spec add_sub_schema_violations([violation()], Issue.t()) :: [violation()]
  defp add_sub_schema_violations(acc, %Issue{} = issue) do
    acc
    |> add_struct_violations(:confidence, issue.confidence, &Confidence.validate/1, :nmnd)
    |> add_struct_violations(:blast_radius, issue.blast_radius, &BlastRadius.validate/1, :seal)
    |> add_struct_violations(:runtime_state, issue.runtime_state, &RuntimeState.validate/1, :otel)
    |> add_struct_violations(
      :recovery_playbook,
      issue.recovery_playbook,
      &Recovery.validate/1,
      nil
    )
    |> add_struct_violations(:coordination, issue.coordination, &Coordination.validate/1, :wos)
    |> add_pattern_violations(issue.patterns)
  end

  @spec add_struct_violations(
          [violation()],
          atom(),
          term(),
          (term() -> :ok | {:error, [String.t()]}),
          atom() | nil
        ) ::
          [violation()]
  defp add_struct_violations(acc, _path, nil, _validator, _pillar), do: acc

  defp add_struct_violations(acc, path, value, validator, pillar) do
    case validator.(value) do
      :ok ->
        acc

      {:error, reasons} when is_list(reasons) ->
        Enum.reduce(reasons, acc, fn reason, inner ->
          [
            %{path: path, severity: :error, reason: reason, pillar: pillar}
            | inner
          ]
        end)
    end
  end

  @spec add_pattern_violations([violation()], [Pattern.t()]) :: [violation()]
  defp add_pattern_violations(acc, []), do: acc

  defp add_pattern_violations(acc, patterns) when is_list(patterns) do
    patterns
    |> Enum.with_index()
    |> Enum.reduce(acc, fn {pattern, idx}, inner ->
      case Pattern.validate(pattern) do
        :ok ->
          inner

        {:error, reasons} ->
          Enum.reduce(reasons, inner, fn reason, deeper ->
            [
              %{
                path: :"patterns[#{idx}]",
                severity: :error,
                reason: reason,
                pillar: :nmnd
              }
              | deeper
            ]
          end)
      end
    end)
  end

  # ── Severity normalization (strict mode promotes warnings to errors) ──

  @spec normalize_severities([violation()], boolean()) :: [violation()]
  defp normalize_severities(violations, false), do: violations

  defp normalize_severities(violations, true) do
    Enum.map(violations, fn
      %{severity: :warning} = v -> %{v | severity: :error}
      v -> v
    end)
  end
end
