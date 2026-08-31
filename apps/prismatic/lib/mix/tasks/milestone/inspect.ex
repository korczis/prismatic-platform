# DOCS:NO_DOCTEST_OK - Mix task with shell output; covered by test/mix/tasks/milestone/inspect_test.exs
defmodule Mix.Tasks.Milestone.Inspect do
  @shortdoc "Inspect a milestone: status, issues, dependencies, ready work, evidence gaps"

  @moduledoc """
  Shows the state of a milestone — locally from the spec, or reconciled with
  GitLab.

      mix milestone.inspect <key-or-path>
      mix milestone.inspect ares-rate-limiting --remote
      mix milestone.inspect ares-rate-limiting --remote --format json

  With `--remote` the task reads the GitLab milestone and issues (never
  writes), so `done` and human-blocked issues (`status/blocked`) feed the
  readiness computation and drift between GitLab and the spec is reported.

  ## Options

    * `--remote` — reconcile with GitLab (needs `GITLAB_TOKEN`/`GITLAB_PROJECT_ID`)
    * `--format text|json`
  """

  use Mix.Task

  alias Mix.Tasks.Milestone.Shared
  alias Prismatic.Milestones.Execution.Specification
  alias Prismatic.Milestones.GitLab.Cache
  alias Prismatic.Milestones.{Spec, Validation}
  alias Prismatic.Milestones.Spec.Loader

  @switches [remote: :boolean, format: :string]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, positional, invalid} = OptionParser.parse(args, strict: @switches)
    Shared.check_switches!(invalid)
    Shared.bootstrap()
    {spec, path} = Shared.load!(List.first(positional))
    remote? = Keyword.get(opts, :remote, false)

    status_opts = [remote: remote?, cache_path: Loader.cache_path(path)] ++ Shared.client_opts()

    case Prismatic.Milestones.status(spec, status_opts) do
      {:ok, status} ->
        case Shared.format!(opts) do
          "json" -> Shared.print_json(to_map(status))
          _text -> print(spec, status)
        end

      {:error, reason} ->
        Shared.fail("could not reconcile with GitLab: #{inspect(reason)}")
    end
  end

  defp print(spec, status) do
    validation = status.validation
    remote = status.remote

    iids =
      if remote,
        do: Prismatic.Milestones.GitLab.Reconcile.iids(remote),
        else: Cache.iids(status.cache)

    Shared.shell("== Milestone #{spec.key} — #{spec.title} (revision #{Spec.revision(spec)})")
    print_remote_milestone(remote)
    Shared.shell("\nIssues:")

    Enum.each(spec.issues, fn issue ->
      state = issue_state(issue.key, validation, remote)

      ref =
        case Map.get(iids, issue.key),
          do: (
            nil -> "—"
            iid -> "##{iid}"
          )

      requires =
        if issue.requires == [], do: "", else: " requires #{Enum.join(issue.requires, ", ")}"

      Shared.shell(
        "  #{String.pad_trailing(state, 11)} #{String.pad_trailing(ref, 6)} #{issue.key} — #{issue.title}#{requires}"
      )
    end)

    Shared.print_graph(validation.graph)
    Shared.print_readiness(validation)
    print_execution(status.execution)
    print_evidence_gaps(spec)
    if remote, do: Shared.print_drift(remote.drift)
    Shared.print_findings(validation.findings)
    Shared.print_autonomy(validation)
    :ok
  end

  defp print_remote_milestone(nil), do: Shared.shell("GitLab: not reconciled (pass --remote)")

  defp print_remote_milestone(%{milestone: nil}),
    do: Shared.shell("GitLab: no milestone with this title yet")

  defp print_remote_milestone(%{milestone: milestone, issues: issues}) do
    Shared.shell(
      "GitLab: milestone ##{milestone.iid} (#{milestone.state}) #{milestone.web_url} · #{map_size(issues)} matched issue(s)"
    )
  end

  defp issue_state(key, validation, remote) do
    remote_status = if remote, do: Map.get(remote.statuses, key)

    cond do
      key in validation.done ->
        "done"

      remote_status in [:in_progress, :review, :verifying, :completed] ->
        Atom.to_string(remote_status)

      key in validation.ready ->
        "ready"

      Map.has_key?(validation.blocked, key) ->
        "blocked"

      true ->
        "draft"
    end
  end

  defp print_execution(plan) when map_size(plan) == 0,
    do: Shared.shell("\nExecution: no ready issues")

  defp print_execution(plan) do
    Shared.shell("\nExecution (ready issues):")

    Enum.each(plan, fn {key,
                        %{requirement: requirement, candidates: candidates, verdict: verdict}} ->
      names =
        Enum.map_join(
          candidates,
          ", ",
          &"#{&1.provider}#{if &1.eligible?, do: "", else: " (missing #{Enum.join(&1.missing, ",")})"}"
        )

      names = if names == "", do: "no executors configured", else: names

      Shared.shell(
        "  #{key}: #{verdict} · needs #{Enum.join(requirement.capabilities, ", ")} · L#{requirement.autonomy} · #{names}"
      )
    end)
  end

  defp print_evidence_gaps(spec) do
    Shared.shell("\nEvidence:")

    if spec.evidence == [] do
      Shared.shell("  no evidence requirements declared")
    else
      Enum.each(spec.evidence, &Shared.shell("  - #{&1.kind}: #{&1.description}"))
    end

    missing =
      Enum.filter(
        spec.issues,
        &(&1.evidence == [] and &1.kind in [:implementation, :infrastructure])
      )

    unless missing == [] do
      Shared.shell(
        "  issues without evidence requirements: " <> Enum.map_join(missing, ", ", & &1.key)
      )
    end

    unresolved = Spec.unresolved_decisions(spec)

    unless unresolved == [] do
      Shared.shell("  unresolved decisions: " <> Enum.map_join(unresolved, ", ", & &1.id))
    end

    :ok
  end

  defp to_map(status) do
    %{
      validation: Validation.to_map(status.validation),
      remote:
        status.remote &&
          %{
            milestone:
              status.remote.milestone &&
                Map.take(status.remote.milestone, [:id, :iid, :title, :state, :web_url]),
            issues:
              Map.new(status.remote.issues, fn {key, issue} ->
                {key, Map.take(issue, [:iid, :state, :labels, :web_url])}
              end),
            statuses: status.remote.statuses,
            drift: status.remote.drift,
            unmatched: Enum.map(status.remote.unmatched, &Map.take(&1, [:iid, :title]))
          },
      execution:
        Map.new(status.execution, fn {key, entry} ->
          {key,
           %{
             verdict: entry.verdict,
             capabilities: entry.requirement.capabilities,
             autonomy: entry.requirement.autonomy,
             candidates:
               Enum.map(entry.candidates, &Map.take(&1, [:provider, :eligible?, :missing])),
             specification: Specification.to_map(entry.specification)
           }}
        end),
      cache: status.cache
    }
  end
end
