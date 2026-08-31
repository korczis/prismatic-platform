# DOCS:NO_DOCTEST_OK - Renders multi-kilobyte Markdown documents; covered by test/prismatic/milestones/render_test.exs
defmodule Prismatic.Milestones.Render do
  @moduledoc """
  Renders a milestone specification as GitLab-flavoured Markdown.

  The milestone description follows the section template already live in
  this project's GitLab milestones (`# Objective / # Scope / # Exit Criteria /
  # Evidence Sources / # Non-Goals / # Current Status / # Risks / # Validation`)
  and appends the planning-plane sections a human needs to understand the
  milestone without tooling (decisions, assumptions, the issue index).

  Issue descriptions satisfy the GITL policy (`## Summary` and
  `## Acceptance Criteria` are always present) and are proportional: optional
  sections are omitted when empty. Every rendered body is wrapped in a
  `Prismatic.Milestones.Marker` managed region so projection stays idempotent
  and human edits outside the region survive updates.
  """

  alias Prismatic.Milestones.{Doctrine, IssueSpec, Marker, Spec, Validation}

  @doc "Milestone title as projected to GitLab."
  @spec milestone_title(Spec.t()) :: String.t()
  def milestone_title(%Spec{title: title}), do: title || ""

  @doc "Issue title as projected to GitLab."
  @spec issue_title(IssueSpec.t()) :: String.t()
  def issue_title(%IssueSpec{title: title}), do: title || ""

  @doc """
  Renders the managed region of the milestone description.

  Options: `:validation` (a `Prismatic.Milestones.Validation` for the status
  section), `:iids` (map of issue key to GitLab iid for the issue index).
  """
  @spec milestone_description(Spec.t(), keyword()) :: String.t()
  def milestone_description(%Spec{} = spec, opts \\ []) do
    validation = Keyword.get(opts, :validation)

    applicability =
      if validation, do: validation.milestone_applicability, else: Doctrine.resolve(spec.doctrine)

    body =
      [
        section("# Objective", objective(spec)),
        section("# Scope", bullets(spec.scope.included, "Nothing declared in scope yet.")),
        section("# Exit Criteria", criteria(spec.acceptance)),
        section("# Evidence Sources", evidence(spec.evidence)),
        section("# Non-Goals", bullets(spec.scope.excluded, "No explicit exclusions.")),
        section("# Risks", risks(spec.risks)),
        section("# Validation", validation_lines(applicability)),
        section("# Decisions", decisions(spec)),
        optional_section("# Assumptions", bullets(spec.assumptions, nil)),
        footer(spec)
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join("\n\n")

    Marker.wrap(body, %{spec: spec.key, issue: nil, rev: Spec.revision(spec)})
  end

  @doc """
  Renders the derived-state region of the milestone description (`# Current
  Status` and the issue index). This region is regenerated on every sync and
  is never treated as human-edited; the specification region above it is.

  Options as for `milestone_description/2`.
  """
  @spec milestone_status(Spec.t(), keyword()) :: String.t()
  def milestone_status(%Spec{} = spec, opts \\ []) do
    validation = Keyword.get(opts, :validation)
    iids = Keyword.get(opts, :iids, %{})

    body =
      [
        section("# Current Status", status(spec, validation)),
        section("# Issues", issue_index(spec, validation, iids))
      ]
      |> Enum.join("\n\n")

    Marker.wrap_status(body)
  end

  @doc """
  The complete milestone description: specification region followed by the
  status region.
  """
  @spec milestone_full_description(Spec.t(), keyword()) :: String.t()
  def milestone_full_description(%Spec{} = spec, opts \\ []) do
    milestone_description(spec, opts) <> "\n\n" <> milestone_status(spec, opts)
  end

  @doc """
  Renders the managed region of one issue description.

  Options: `:validation`, `:iids` (to link `requires` entries to `#iid`).
  """
  @spec issue_description(Spec.t(), IssueSpec.t(), keyword()) :: String.t()
  def issue_description(%Spec{} = spec, %IssueSpec{} = issue, opts \\ []) do
    validation = Keyword.get(opts, :validation)
    iids = Keyword.get(opts, :iids, %{})

    applicability =
      case validation do
        %Validation{applicability: map} when is_map_key(map, issue.key) -> map[issue.key]
        _other -> Doctrine.resolve(spec.doctrine, issue.doctrine)
      end

    body =
      [
        section("## Summary", issue.objective || "_No objective stated._"),
        optional_section("## Context", issue.context),
        optional_section("## Current State", issue.current_state),
        optional_section("## Desired State", issue.desired_state),
        section("## Scope", scope(issue.scope)),
        optional_section("## Constraints", bullets(issue.constraints, nil)),
        section("## Dependencies", dependencies(spec, issue, iids)),
        section("## Acceptance Criteria", criteria(issue.acceptance)),
        section("## Required Validation", required_validation(issue, applicability)),
        optional_section("## Regression Requirements", bullets(issue.regression, nil)),
        optional_section("## Evidence Required", bullets(issue.evidence, nil)),
        optional_section("## Risks", bullets(issue.risks, nil)),
        section(
          "## Doctrine Applicability",
          doctrine_table(applicability, issue.kind != :decision)
        ),
        section("## Execution", execution(spec, issue)),
        section("## Completion Report", completion_report()),
        issue_footer(spec)
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join("\n\n")

    Marker.wrap(body, %{spec: spec.key, issue: issue.key, rev: Spec.revision(spec)})
  end

  # -- milestone sections --------------------------------------------------------

  defp objective(%Spec{intent: intent}) do
    outcome = intent.outcome || "_Desired outcome not stated._"
    problem = if intent.problem, do: "\n\n**Problem**: #{intent.problem}", else: ""
    outcome <> problem
  end

  defp criteria([]), do: "_None declared._"

  defp criteria(criteria) do
    Enum.map_join(criteria, "\n", fn criterion ->
      verify =
        if criterion.verification_method,
          do: " — _verify_: `#{criterion.verification_method}`",
          else: ""

      "- [ ] **#{criterion.priority}** #{criterion.description}#{verify}"
    end)
  end

  defp evidence([]), do: "_No evidence requirements declared._"
  defp evidence(items), do: Enum.map_join(items, "\n", &"- **#{&1.kind}**: #{&1.description}")

  defp status(%Spec{} = spec, nil),
    do: "Planned — #{length(spec.issues)} issue(s); not yet validated."

  defp status(%Spec{}, %Validation{} = validation) do
    summary = Validation.summary(validation)
    verdict = validation.autonomy.verdict |> Atom.to_string() |> String.upcase()

    [
      "- Issues: #{summary.issues} (ready #{summary.ready}, blocked #{summary.blocked}, done #{summary.done})",
      "- Findings: #{summary.errors} error(s), #{summary.warnings} warning(s)",
      "- Autonomous execution: **#{verdict}**#{autonomy_suffix(validation.autonomy)}"
    ]
    |> Enum.join("\n")
  end

  defp autonomy_suffix(%{verdict: :allowed, level: level}), do: " at L#{level}"

  defp autonomy_suffix(%{reasons: reasons}),
    do: " (#{length(reasons)} reason(s), see `mix milestone.validate`)"

  defp risks([]), do: "_No risks declared._"

  defp risks(risks) do
    header = "| Id | Severity | Risk | Mitigation |\n|---|---|---|---|"

    rows =
      Enum.map_join(risks, "\n", fn risk ->
        "| #{risk.id} | #{risk.severity} | #{risk.description} | #{risk.mitigation || "—"} |"
      end)

    header <> "\n" <> rows
  end

  defp validation_lines(applicability) do
    universal = classes(applicability, :universal)
    applicable = classes(applicability, :applicable)
    waived = Enum.filter(applicability, &match?({_, {:not_applicable, _}}, &1))
    commands = Doctrine.validation_commands(applicability)

    ([
       "- Universal pillars: " <> join_or_none(universal),
       "- Applicable pillars: " <> join_or_none(applicable),
       "- Waived: " <> waived_text(waived),
       "- Commands:" <> if(commands == [], do: " _none_", else: "")
     ] ++ Enum.map(commands, fn {_pillar, command} -> "  - `#{command}`" end))
    |> Enum.join("\n")
  end

  defp decisions(%Spec{decisions: []}), do: "_No recorded decisions._"

  defp decisions(%Spec{decisions: decisions}) do
    Enum.map_join(decisions, "\n", fn decision ->
      alternatives =
        if decision.alternatives == [],
          do: "",
          else: " Rejected: #{Enum.join(decision.alternatives, "; ")}."

      rationale = if decision.rationale in [nil, ""], do: "", else: " — #{decision.rationale}"

      "- **#{decision.id}** (#{decision.status}) #{decision.question} → #{decision.decision}#{rationale}#{alternatives}"
    end)
  end

  defp issue_index(%Spec{issues: []}, _validation, _iids), do: "_No issues yet._"

  defp issue_index(%Spec{issues: issues}, validation, iids) do
    header = "| Key | Issue | Requires | State |\n|---|---|---|---|"

    rows =
      Enum.map_join(issues, "\n", fn issue ->
        ref = issue_ref(issue.key, iids)

        requires =
          if issue.requires == [],
            do: "—",
            else: Enum.map_join(issue.requires, ", ", &issue_ref(&1, iids))

        "| `#{issue.key}` | #{ref} #{issue.title} | #{requires} | #{issue_state(issue.key, validation)} |"
      end)

    header <> "\n" <> rows
  end

  defp issue_state(_key, nil), do: "planned"

  defp issue_state(key, %Validation{} = validation) do
    cond do
      key in validation.done -> "done"
      key in validation.ready -> "ready"
      Map.has_key?(validation.blocked, key) -> "blocked"
      true -> "planned"
    end
  end

  defp footer(%Spec{} = spec) do
    source = if spec.metadata.source, do: ", source `#{spec.metadata.source}`", else: ""

    "---\n_Generated from milestone spec `#{spec.key}` revision #{Spec.revision(spec)}#{source}. " <>
      "Edit the spec, not this block; text outside the managed block is preserved._"
  end

  # -- issue sections ----------------------------------------------------------

  defp scope(%{included: included, excluded: excluded}) do
    [
      "**Included**\n" <> bullets(included, "_Not narrowed — inherits the milestone scope._"),
      "**Explicitly excluded**\n" <> bullets(excluded, "_None._")
    ]
    |> Enum.join("\n\n")
  end

  defp dependencies(%Spec{} = spec, %IssueSpec{} = issue, iids) do
    requires =
      Enum.map(issue.requires, fn key ->
        title =
          case Spec.issue(spec, key),
            do: (
              nil -> "(unknown issue)"
              dep -> dep.title
            )

        "- requires `#{key}` #{issue_ref(key, iids)} — #{title}"
      end)

    relates = Enum.map(issue.relates, &"- relates to `#{&1}` #{issue_ref(&1, iids)}")
    supersedes = Enum.map(issue.supersedes, &"- supersedes `#{&1}` #{issue_ref(&1, iids)}")

    decisions =
      Enum.map(issue.decisions, &"- depends on decision **#{&1}**#{decision_status(spec, &1)}")

    discovered =
      if issue.discovered_from, do: ["- discovered from `#{issue.discovered_from}`"], else: []

    case requires ++ relates ++ supersedes ++ decisions ++ discovered do
      [] -> "None — this issue is a root of the milestone DAG."
      lines -> Enum.join(lines, "\n")
    end
  end

  defp decision_status(spec, id) do
    case Spec.decision(spec, id) do
      nil -> " (not found in spec)"
      decision -> " (#{decision.status})"
    end
  end

  defp required_validation(%IssueSpec{} = issue, applicability) do
    declared = Enum.map(issue.validation, &"- `#{&1}`")

    doctrine =
      Enum.map(Doctrine.validation_commands(applicability), fn {pillar, command} ->
        "- `#{command}` (#{pillar})"
      end)

    case declared ++ doctrine do
      [] -> "_No validation declared — the validator flags this._"
      lines -> Enum.join(lines, "\n")
    end
  end

  defp doctrine_table(applicability, executable?) do
    classified = Enum.reject(applicability, &match?({_, :unknown}, &1))
    unclassified = Doctrine.unclassified(applicability)

    rows =
      classified
      |> Enum.sort_by(fn {pillar, _} -> Atom.to_string(pillar) end)
      |> Enum.map_join("\n", fn {pillar, class} ->
        "| #{pillar} | #{class_name(class)} | #{class_rationale(class)} |"
      end)

    table =
      if rows == "" do
        "_No pillar classified._"
      else
        "| Pillar | Applicability | Rationale |\n|---|---|---|\n" <> rows
      end

    if unclassified == [] do
      table
    else
      consequence = if executable?, do: " — blocks autonomous execution.", else: "."
      "#{table}\n\n**Unclassified wired pillars**: #{Enum.join(unclassified, ", ")}#{consequence}"
    end
  end

  defp class_name({:not_applicable, _}), do: "not applicable"
  defp class_name(class), do: Atom.to_string(class)
  defp class_rationale({:not_applicable, rationale}), do: rationale
  defp class_rationale(_class), do: "—"

  defp execution(%Spec{} = spec, %IssueSpec{} = issue) do
    autonomy = issue.execution.autonomy || spec.execution.autonomy

    capabilities =
      if issue.execution.capabilities == [],
        do: "defaults for kind",
        else: Enum.join(issue.execution.capabilities, ", ")

    estimate =
      if issue.estimate_minutes, do: "\n- Estimate: #{issue.estimate_minutes} min", else: ""

    "- Kind: #{issue.kind}\n- Required capabilities: #{capabilities}\n- Autonomy: L#{autonomy} (milestone policy L#{spec.execution.autonomy})" <>
      estimate
  end

  defp completion_report do
    "_Filled by the executor when the work lands: what changed (commits/MR), validation results, " <>
      "evidence links, discovered dependencies or follow-up issues, and any scope question escalated._"
  end

  defp issue_footer(%Spec{} = spec) do
    "---\n_Part of milestone **#{spec.title}** (spec `#{spec.key}`, revision #{Spec.revision(spec)}). " <>
      "The block between the markers is generated; write below it._"
  end

  # -- shared helpers ---------------------------------------------------------

  defp section(heading, body), do: heading <> "\n\n" <> body

  defp optional_section(_heading, nil), do: nil
  defp optional_section(_heading, ""), do: nil
  defp optional_section(heading, body), do: section(heading, body)

  defp bullets([], nil), do: nil
  defp bullets([], empty_text), do: empty_text
  defp bullets(items, _empty_text), do: Enum.map_join(items, "\n", &"- #{&1}")

  defp classes(applicability, class) do
    applicability
    |> Enum.filter(fn {_pillar, c} -> c == class end)
    |> Enum.map(&elem(&1, 0))
    |> Enum.sort()
  end

  defp join_or_none([]), do: "_none_"
  defp join_or_none(items), do: Enum.map_join(items, ", ", &"`#{&1}`")

  defp waived_text([]), do: "_none_"

  defp waived_text(waived) do
    Enum.map_join(waived, "; ", fn {pillar, {:not_applicable, rationale}} ->
      "`#{pillar}` (#{rationale})"
    end)
  end

  defp issue_ref(key, iids) do
    case Map.get(iids, key) do
      nil -> "(not yet in GitLab)"
      iid -> "##{iid}"
    end
  end
end
