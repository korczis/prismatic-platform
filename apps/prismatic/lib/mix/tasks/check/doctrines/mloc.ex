# TACH:EXEMPT - Enforcement infrastructure, not business logic
defmodule Mix.Tasks.Check.Doctrines.Mloc do
  @moduledoc """
  MLOC (Migration Locality) doctrine enforcement.

  Forbids new Ecto migration files under `apps/<X>/priv/repo/migrations/`
  unless the owning app defines a real `use Ecto.Repo` module. Apps whose
  `<X>.Repo` only delegates to `Prismatic.Repo` (or that have no Repo
  module at all) MUST place their migrations in
  `apps/prismatic/priv/repo/migrations/`.

  See `.aiad/policies/mloc-migration-locality.policy.md` for the full
  doctrine + bypass mechanisms + convergence targets.

  ## Modes

  - `--changed` (pre-commit): only newly-ADDED migrations are checked.
    Modifications to pre-existing migrations are out of scope for MLOC
    (the NWB pillar handles modify-don't-mutate semantics).
  - Full-scan (CI / `mix check.doctrines --pillar mloc`): every migration
    in the tree is checked, surfacing pre-existing orphans for tracked
    convergence work.

  ## Whitelist marker

  `# MLOC_OK: <reason >=10 chars>` within the migration's first 5 lines.
  Forbidden words in reason: `TODO`, `FIXME`, `TBD`, `LATER`.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @migration_path_re ~r"^apps/[^/]+/priv/repo/migrations/[^/]+\.exs$"
  @real_repo_re ~r/^[[:space:]]*use[[:space:]]+Ecto\.Repo/m
  @whitelist_re ~r/#\s*MLOC_OK:\s*\S.{9,}/
  @forbidden_reason_words ~w(TODO FIXME TBD LATER)
  @canonical "apps/prismatic/priv/repo/migrations/"

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(_files, opts) do
    candidates =
      if opts[:changed] do
        added_staged_migrations()
      else
        all_tree_migrations()
      end

    violations =
      candidates
      |> Enum.reject(&whitelisted?/1)
      |> Enum.filter(&missing_real_repo?/1)
      |> Enum.map(&build_violation/1)

    Helpers.to_result(violations)
  end

  defp added_staged_migrations do
    case System.cmd("git", ["diff", "--cached", "--name-only", "--diff-filter=A"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&Regex.match?(@migration_path_re, &1))

      _ ->
        []
    end
  end

  defp all_tree_migrations do
    "apps/*/priv/repo/migrations/*.exs"
    |> Path.wildcard()
    |> Enum.sort()
  end

  defp whitelisted?(path) do
    case File.read(path) do
      {:ok, content} ->
        head =
          content
          |> String.split("\n", parts: 6)
          |> Enum.take(5)
          |> Enum.join("\n")

        Regex.match?(@whitelist_re, head) and not contains_forbidden_word?(head)

      _ ->
        false
    end
  end

  defp contains_forbidden_word?(head) do
    Enum.any?(@forbidden_reason_words, fn word ->
      Regex.match?(~r/#\s*MLOC_OK:[^\n]*\b#{word}\b/i, head)
    end)
  end

  defp missing_real_repo?(migration_path) do
    app_dir = owning_app_dir(migration_path)
    not real_repo_present?(app_dir)
  end

  defp owning_app_dir(migration_path) do
    Regex.replace(~r"/priv/repo/migrations/.*", migration_path, "")
  end

  defp real_repo_present?(app_dir) do
    lib_dir = Path.join(app_dir, "lib")

    if File.dir?(lib_dir) do
      "#{lib_dir}/**/*.ex"
      |> Path.wildcard()
      |> Enum.any?(&file_uses_ecto_repo?/1)
    else
      false
    end
  end

  defp file_uses_ecto_repo?(path) do
    case File.read(path) do
      {:ok, content} -> Regex.match?(@real_repo_re, content)
      _ -> false
    end
  end

  defp build_violation(migration_path) do
    app = owning_app_dir(migration_path)

    Helpers.violation(
      migration_path,
      "migration_locality",
      "migration lives under #{app}/priv/repo/migrations/ but #{app} has no real `use Ecto.Repo` module — move to #{@canonical} or add a real Repo to the app",
      :mloc
    )
  end
end
