defmodule Prismatic.Milestones.Validator do
  @moduledoc """
  The milestone "compiler": turns a `Prismatic.Milestones.Spec` into a
  `Prismatic.Milestones.Validation` — structured findings, the derived issue
  graph, doctrine applicability per issue, ready/blocked work and an autonomy
  verdict.

  Findings have stable codes (`Prismatic.Milestones.Finding.codes/0`). The set
  started from concrete defects observed in this repository's GitLab history
  (issues without acceptance criteria that never close, milestones with no
  exit criteria, doctrine "compliance" asserted without applicability) and
  grows only with verified needs.

  ## Autonomy verdict

  `:blocked` when any `:error` finding exists or when a finding with one of
  the autonomy-blocking codes exists (`unresolved_decision`,
  `unclassified_pillar`, `unverifiable_acceptance_criterion`,
  `missing_validation_command`, `universal_pillars_unresolved`). Otherwise
  `:allowed` at the milestone's declared autonomy level.
  """

  alias Prismatic.Milestones.{
    Doctrine,
    Execution,
    Finding,
    Graph,
    IssueSpec,
    Spec,
    Telemetry,
    Validation
  }

  @autonomy_blocking_codes [
    :unresolved_decision,
    :unclassified_pillar,
    :unverifiable_acceptance_criterion,
    :missing_validation_command,
    :universal_pillars_unresolved
  ]

  @executable_kinds [
    :implementation,
    :infrastructure,
    :documentation,
    :validation,
    :investigation
  ]
  # A threshold is a number with a unit (percentages carry no word boundary),
  # a percentile, or a multiplier; bare counts ("all 3 tests pass") are not.
  @measurable ~r/\d+(\.\d+)?\s?(%|percent)|\d+(\.\d+)?\s?(ms|s|sec|seconds|minutes|min|MB|GB|KB|requests?|req|rps|qps|calls?|x|times)\b|\bp\d{2}\b/i
  @security_terms ~r/\b(seal|security|audit|auth|secret|secrets|injection|sobelow)\b/i

  @doc """
  Validates a spec.

  Options:

    * `:done` — `MapSet` of issue keys already completed (from GitLab)
    * `:blocked` — map of issue key to an external blocking reason (a human
      `blocked` / `status/blocked` label in GitLab; readiness itself is never
      written back as a label)
    * `:emit_telemetry?` — default `true`

  A spec without intent, scope, acceptance or issues is invalid and blocks
  autonomy:

      iex> {:ok, spec} = Prismatic.Milestones.Spec.new(%{"key" => "k", "title" => "t"})
      iex> validation = Prismatic.Milestones.Validator.validate(spec)
      iex> {Prismatic.Milestones.Validation.valid?(validation), validation.autonomy.verdict}
      {false, :blocked}
  """
  @spec validate(Spec.t(), keyword()) :: Validation.t()
  def validate(%Spec{} = spec, opts \\ []) do
    done = Keyword.get(opts, :done, MapSet.new())
    external_blocked = Keyword.get(opts, :blocked, %{})

    Telemetry.span(:validate, %{key: spec.key}, fn ->
      graph = Graph.build(spec.issues)
      milestone_applicability = Doctrine.resolve(spec.doctrine, nil)

      applicability =
        Map.new(spec.issues, fn issue ->
          {issue.key, Doctrine.resolve(spec.doctrine, issue.doctrine)}
        end)

      decision_blocked = decision_blocks(spec)

      readiness = Graph.ready(graph, done, Map.merge(decision_blocked, external_blocked))

      findings =
        List.flatten([
          structural_findings(spec),
          milestone_findings(spec, milestone_applicability),
          graph_findings(graph),
          Enum.map(spec.issues, &issue_findings(spec, &1, applicability[&1.key])),
          decision_findings(spec)
        ])

      validation = %Validation{
        spec: spec,
        findings: findings,
        graph: graph,
        milestone_applicability: milestone_applicability,
        applicability: applicability,
        ready: readiness.ready,
        blocked: readiness.blocked,
        done: readiness.done
      }

      validation = %{validation | autonomy: autonomy(validation)}

      {validation,
       %{key: spec.key, errors: length(Finding.errors(findings)), findings: length(findings)}}
    end)
  end

  @doc """
  Codes that block autonomous execution even though they are not errors.

      iex> :unresolved_decision in Prismatic.Milestones.Validator.autonomy_blocking_codes()
      true
  """
  @spec autonomy_blocking_codes() :: [atom()]
  def autonomy_blocking_codes, do: @autonomy_blocking_codes

  # -- milestone level ----------------------------------------------------------

  defp structural_findings(%Spec{} = spec) do
    problems = Enum.map(spec.problems, &Finding.new(:invalid_field, path_of(&1), &1))

    issue_problems =
      Enum.flat_map(spec.issues, fn issue ->
        Enum.map(issue.problems, &Finding.new(:invalid_field, path_of(&1), &1))
      end)

    pillars =
      Enum.map(
        spec.unknown_pillars,
        &Finding.new(:unknown_pillar, "doctrine", "unknown pillar #{inspect(&1)}")
      )

    issue_pillars =
      Enum.flat_map(spec.issues, fn issue ->
        Enum.map(
          issue.unknown_pillars,
          &Finding.new(
            :unknown_pillar,
            "issues.#{issue.key}.doctrine",
            "unknown pillar #{inspect(&1)}"
          )
        )
      end)

    schema =
      if spec.schema_version == Spec.schema_version() do
        []
      else
        [
          Finding.new(
            :unsupported_schema_version,
            "schema_version",
            "got #{inspect(spec.schema_version)}"
          )
        ]
      end

    problems ++ issue_problems ++ pillars ++ issue_pillars ++ schema
  end

  defp milestone_findings(%Spec{} = spec, applicability) do
    [
      milestone_identity_findings(spec),
      milestone_convergence_findings(spec),
      milestone_doctrine_findings(spec, applicability),
      Enum.map(spec.acceptance, &criterion_findings(&1, "acceptance"))
    ]
    |> List.flatten()
    |> Enum.filter(&match?(%Finding{}, &1))
  end

  defp milestone_identity_findings(%Spec{} = spec) do
    [
      blank?(spec.key) && Finding.new(:missing_key, "key", "milestone key is required"),
      blank?(spec.title) && Finding.new(:missing_title, "title", "milestone title is required"),
      (blank?(spec.intent.problem) or blank?(spec.intent.outcome)) &&
        Finding.new(
          :missing_intent,
          "intent",
          "intent.problem and intent.outcome are both required"
        ),
      spec.scope.included == [] &&
        Finding.new(:missing_scope, "scope.included", "nothing is declared in scope")
    ]
  end

  defp milestone_convergence_findings(%Spec{} = spec) do
    [
      spec.issues == [] && Finding.new(:no_issues, "issues", "no issues implement this milestone"),
      missing_final_validation?(spec) &&
        Finding.new(
          :missing_final_validation,
          "acceptance",
          "declare milestone acceptance criteria or add an issue of kind validation"
        )
    ]
  end

  defp milestone_doctrine_findings(%Spec{} = spec, applicability) do
    [
      (spec.doctrine.universal == nil and Doctrine.universal() == []) &&
        Finding.new(
          :universal_pillars_unresolved,
          "doctrine.universal",
          "could not derive the universal pillar set from mix.exs; declare doctrine.universal explicitly"
        ),
      Enum.map(Doctrine.unjustified_waivers(applicability), fn pillar ->
        Finding.new(
          :not_applicable_without_rationale,
          "doctrine.not_applicable.#{pillar}",
          "waiver needs a rationale"
        )
      end)
    ]
  end

  defp missing_final_validation?(%Spec{} = spec) do
    spec.acceptance == [] and not Enum.any?(spec.issues, &(&1.kind == :validation))
  end

  # -- graph --------------------------------------------------------------------

  defp graph_findings(%Graph{} = graph) do
    duplicates =
      Enum.map(
        graph.duplicates,
        &Finding.new(:duplicate_issue_key, "issues.#{&1}", "duplicate key #{inspect(&1)}")
      )

    missing =
      Enum.map(graph.missing, fn {key, dep} ->
        Finding.new(
          :unknown_dependency,
          "issues.#{key}.requires",
          "requires unknown issue #{inspect(dep)}",
          %{
            dependency: dep
          }
        )
      end)

    self_deps =
      Enum.map(
        graph.self_dependencies,
        &Finding.new(:self_dependency, "issues.#{&1}.requires", "requires itself")
      )

    cycles =
      Enum.map(graph.cycles, fn cycle ->
        Finding.new(
          :dag_cycle,
          "issues",
          "dependency cycle: #{Enum.join(cycle ++ [hd(cycle)], " -> ")}",
          %{cycle: cycle}
        )
      end)

    redirected =
      Enum.flat_map(graph.superseded, fn {old, new} ->
        graph.keys
        |> Enum.filter(fn key -> new in Map.get(graph.requires, key, []) and key != new end)
        |> Enum.map(fn key ->
          Finding.new(
            :superseded_dependency,
            "issues.#{key}.requires",
            "#{old} is superseded by #{new}",
            %{
              from: old,
              to: new
            }
          )
        end)
      end)

    duplicates ++ missing ++ self_deps ++ cycles ++ redirected
  end

  # -- issues -------------------------------------------------------------------

  defp issue_findings(%Spec{} = spec, %IssueSpec{} = issue, applicability) do
    path = "issues.#{issue.key}"
    executable? = issue.kind in @executable_kinds

    [
      issue_identity_findings(issue, path),
      issue_contract_findings(issue, path, executable?),
      decision_reference_findings(spec, issue, path),
      doctrine_issue_findings(issue, applicability, path, executable?),
      autonomy_findings(spec, issue, path),
      capability_findings(issue, path)
    ]
    |> List.flatten()
    |> Enum.filter(&match?(%Finding{}, &1))
  end

  defp issue_identity_findings(%IssueSpec{} = issue, path) do
    [
      blank?(issue.key) && Finding.new(:issue_missing_key, path, "issue key is required"),
      blank?(issue.title) &&
        Finding.new(:issue_missing_title, path <> ".title", "issue title is required"),
      String.length(issue.title || "") >= 100 &&
        Finding.new(
          :issue_title_too_long,
          path <> ".title",
          "#{String.length(issue.title)} characters"
        ),
      blank?(issue.objective) &&
        Finding.new(:issue_missing_objective, path <> ".objective", "objective is required"),
      is_nil(issue.scope_label) &&
        Finding.new(:missing_scope_label, path <> ".scope_label", "no scope/* label")
    ]
  end

  defp issue_contract_findings(%IssueSpec{} = issue, path, executable?) do
    [
      (executable? and issue.acceptance == []) &&
        Finding.new(
          :missing_acceptance_criteria,
          path <> ".acceptance",
          "at least one acceptance criterion is required"
        ),
      Enum.map(issue.acceptance, &criterion_findings(&1, path <> ".acceptance")),
      (issue.kind in [:implementation, :infrastructure] and issue.validation == []) &&
        Finding.new(
          :missing_validation_command,
          "#{path}.validation",
          "no validation command declared"
        )
    ]
  end

  defp criterion_findings(criterion, path) do
    if blank?(criterion.verification_method) do
      Finding.new(
        :unverifiable_acceptance_criterion,
        path,
        "no verification method for: #{criterion.description}"
      )
    else
      []
    end
  end

  defp decision_reference_findings(spec, issue, path) do
    Enum.map(issue.decisions, fn id ->
      case Spec.decision(spec, id) do
        nil ->
          Finding.new(
            :unknown_decision_reference,
            "#{path}.decisions",
            "unknown decision #{inspect(id)}"
          )

        _decision ->
          []
      end
    end)
  end

  defp doctrine_issue_findings(issue, applicability, path, executable?) do
    unclassified =
      if executable? do
        Enum.map(Doctrine.unclassified(applicability), fn pillar ->
          Finding.new(
            :unclassified_pillar,
            "#{path}.doctrine",
            "#{pillar} is neither applicable nor waived",
            %{
              pillar: pillar
            }
          )
        end)
      else
        []
      end

    waivers =
      Enum.map(Doctrine.unjustified_waivers(applicability), fn pillar ->
        Finding.new(
          :not_applicable_without_rationale,
          "#{path}.doctrine.not_applicable.#{pillar}",
          "waiver needs a rationale"
        )
      end)

    security =
      if executable? and Map.get(applicability, :seal) == :applicable and
           not mentions_security?(issue) do
        Finding.new(
          :security_without_validation,
          path <> ".validation",
          "SEAL applicable but no security validation listed"
        )
      else
        []
      end

    perf =
      if executable? and Map.get(applicability, :perf) == :applicable and not measurable?(issue) do
        Finding.new(
          :perf_without_measurable_criterion,
          path <> ".acceptance",
          "PERF applicable but no acceptance criterion states a measurable threshold"
        )
      else
        []
      end

    [unclassified, waivers, security, perf]
  end

  defp mentions_security?(issue) do
    Enum.any?(issue.validation ++ issue.regression, &Regex.match?(@security_terms, &1))
  end

  defp measurable?(issue) do
    Enum.any?(issue.acceptance, &Regex.match?(@measurable, &1.description || ""))
  end

  defp autonomy_findings(spec, issue, path) do
    case issue.execution.autonomy do
      level when is_integer(level) and level > spec.execution.autonomy ->
        Finding.new(
          :autonomy_exceeds_policy,
          path <> ".execution.autonomy",
          "issue asks for L#{level}, milestone allows up to L#{spec.execution.autonomy}"
        )

      _other ->
        []
    end
  end

  defp capability_findings(issue, path) do
    unknown = Execution.unknown_capabilities(issue.execution.capabilities)

    Enum.map(unknown, fn capability ->
      Finding.new(
        :unknown_capability,
        "#{path}.execution.capabilities",
        "unknown capability #{inspect(capability)}"
      )
    end)
  end

  # -- decisions ----------------------------------------------------------------

  defp decision_findings(%Spec{} = spec) do
    Enum.map(Spec.unresolved_decisions(spec), fn decision ->
      Finding.new(
        :unresolved_decision,
        "decisions.#{decision.id}",
        "#{decision.question} — still proposed",
        %{
          decision: decision.id
        }
      )
    end)
  end

  defp decision_blocks(%Spec{} = spec) do
    unresolved = spec |> Spec.unresolved_decisions() |> MapSet.new(& &1.id)

    spec.issues
    |> Enum.reduce(%{}, fn issue, acc ->
      case Enum.filter(issue.decisions, &MapSet.member?(unresolved, &1)) do
        [] -> acc
        ids -> Map.put(acc, issue.key, {:needs_decision, ids})
      end
    end)
  end

  # -- verdict ------------------------------------------------------------------

  defp autonomy(%Validation{spec: spec, findings: findings}) do
    errors = Finding.errors(findings)
    blocking = Enum.filter(findings, &(&1.code in @autonomy_blocking_codes))

    reasons =
      (errors ++ blocking)
      |> Enum.map(&"#{Finding.label(&1.code)} #{&1.path}: #{&1.message}")
      |> Enum.uniq()

    if reasons == [] do
      %{verdict: :allowed, level: spec.execution.autonomy, reasons: []}
    else
      %{verdict: :blocked, level: 0, reasons: reasons}
    end
  end

  # -- helpers ------------------------------------------------------------------

  defp blank?(nil), do: true
  defp blank?(value) when is_binary(value), do: String.trim(value) == ""
  defp blank?(_other), do: false

  defp path_of(problem) do
    case String.split(problem, ": ", parts: 2) do
      [path, _message] -> path
      _other -> "spec"
    end
  end
end
