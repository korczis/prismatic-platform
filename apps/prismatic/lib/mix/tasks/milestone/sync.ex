# DOCS:NO_DOCTEST_OK - Mix task mutating GitLab; covered by test/mix/tasks/milestone/sync_test.exs
defmodule Mix.Tasks.Milestone.Sync do
  @shortdoc "Project a milestone spec into GitLab (dry-run by default)"

  @moduledoc """
  Projects a validated milestone specification into GitLab: the milestone,
  one issue per issue spec, labels and `relates_to` links for dependencies.

      mix milestone.sync <key-or-path>              # dry run: reconcile + plan, no mutation
      mix milestone.sync <key-or-path> --bodies     # dry run, also print rendered descriptions
      mix milestone.sync <key-or-path> --apply      # execute the plan, write <key>.gitlab.json
      mix milestone.sync <key-or-path> --apply --force-managed

  The projection is idempotent: existing issues are found by their
  correlation marker (title as legacy fallback), so a retry never duplicates.
  Text humans wrote outside the managed region is preserved; a human edit
  inside the region at the current spec revision is skipped unless
  `--force-managed` is given. An invalid spec is refused.

  Needs `GITLAB_TOKEN` and `GITLAB_PROJECT_ID` in the environment (the task
  hands them to the canonical `Prismatic.Issues.Adapters.GitLab`, whose own
  application config only exists in production); optional `GITLAB_API_BASE`
  and `GITLAB_AUTH_SCHEME=bearer|private_token`.

  ## Options

    * `--apply` — perform the operations (default is a dry run)
    * `--bodies` — print the rendered milestone and issue bodies
    * `--force-managed` — overwrite human edits inside managed regions
    * `--format text|json`
  """

  use Mix.Task

  alias Mix.Tasks.Milestone.Shared
  alias Prismatic.Milestones.Validation

  @switches [apply: :boolean, bodies: :boolean, force_managed: :boolean, format: :string]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, positional, invalid} = OptionParser.parse(args, strict: @switches)
    Shared.check_switches!(invalid)
    Shared.bootstrap()
    {spec, path} = Shared.load!(List.first(positional))
    format = Shared.format!(opts)

    projection_opts =
      [force_managed: Keyword.get(opts, :force_managed, false)] ++ Shared.client_opts()

    if Keyword.get(opts, :apply, false) do
      apply(spec, path, projection_opts, format)
    else
      dry_run(spec, projection_opts, format, Keyword.get(opts, :bodies, false))
    end
  end

  defp dry_run(spec, projection_opts, format, bodies?) do
    case Prismatic.Milestones.plan(spec, projection_opts) do
      {:ok, ops, validation, remote} ->
        print_dry_run(spec, ops, validation, remote, format, bodies?)

      {:error, {:invalid_spec, validation}} ->
        print_invalid(validation, format)
        Shared.fail("spec is invalid; fix the errors above before syncing")

      {:error, reason} ->
        Shared.fail("could not reconcile with GitLab: #{inspect(reason)}")
    end
  end

  defp print_dry_run(_spec, ops, validation, remote, "json", _bodies?) do
    Shared.print_json(%{
      dry_run: true,
      valid: Validation.valid?(validation),
      operations: Enum.map(ops, &op_map/1),
      drift: remote.drift,
      summary: Validation.summary(validation)
    })
  end

  defp print_dry_run(spec, ops, validation, remote, _text, bodies?) do
    Shared.shell("== Dry run for #{spec.key} — nothing was sent to GitLab")
    Shared.print_ops(ops)
    Shared.print_drift(remote.drift)
    if bodies?, do: print_bodies(spec, validation)
    :ok
  end

  defp print_invalid(validation, "json"), do: Shared.print_json(Validation.to_map(validation))
  defp print_invalid(validation, _text), do: Shared.print_validation(validation)

  defp apply(spec, path, projection_opts, format) do
    case Prismatic.Milestones.sync(spec, path, projection_opts) do
      {:ok, %{ops: ops, state: state, cache: cache}} ->
        print_applied(spec, path, ops, state, cache, format)

      {:error, {:invalid_spec, validation}} ->
        Shared.print_validation(validation)
        Shared.fail("spec is invalid; nothing was sent to GitLab")

      {:error, {:op_failed, failed, done}} ->
        Shared.print_ops(done)

        Shared.fail(
          "operation failed: " <> Prismatic.Milestones.GitLab.Projection.describe(failed)
        )

      {:error, {:sync_in_progress, lock}} ->
        Shared.fail(
          "another apply of this spec holds the lock #{lock} (#{lock_holder(lock)}); " <>
            "if no apply is running (the previous one was killed), delete the lock file and retry"
        )

      {:error, reason} ->
        Shared.fail("sync failed: #{inspect(reason)}")
    end
  end

  defp lock_holder(lock) do
    case File.read(lock) do
      {:ok, contents} -> String.trim(contents)
      {:error, _reason} -> "holder unknown"
    end
  end

  defp print_applied(_spec, _path, ops, state, cache, "json") do
    Shared.print_json(%{
      applied: true,
      operations: Enum.map(ops, &op_map/1),
      cache: cache,
      drift: state.drift
    })
  end

  defp print_applied(spec, path, ops, state, _cache, _text) do
    Shared.shell("== Synced #{spec.key} to GitLab")
    Shared.print_ops(ops)
    Shared.print_drift(state.drift)
    if state.milestone, do: Shared.shell("\nMilestone: #{state.milestone.web_url}")
    Shared.shell("Cache: #{Prismatic.Milestones.Spec.Loader.cache_path(path)}")
  end

  defp print_bodies(spec, validation) do
    preview = Prismatic.Milestones.preview(spec, validation: validation)
    Shared.shell("\n===== MILESTONE: #{preview.milestone.title}")
    Shared.shell(preview.milestone.description)

    Enum.each(preview.issues, fn issue ->
      Shared.shell(
        "\n===== ISSUE #{issue.key}: #{issue.title} [#{Enum.join(issue.labels, ", ")}]"
      )

      Shared.shell(issue.description)
    end)
  end

  defp op_map(op) do
    op
    |> Map.take([:type, :key, :reason, :outcome])
    |> Map.put(:payload, Map.drop(op.payload, [:description]))
  end
end
