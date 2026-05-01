# TACH:EXEMPT - Scaffolding infrastructure, not business logic
# NMND:EXEMPT - Generates templates with intentional placeholders
# DOCS:NO_DOC_OK - Mix.Task run/1 is standard OTP callback
# DOCS:NO_SPEC_OK - Mix.Task callback
defmodule Mix.Tasks.Readme.Scaffold do
  @moduledoc """
  Auto-generates README.md template files for missing source folders.

  Companion to `mix readme.audit` (read-only) and the RDME doctrine pillar
  (`mix check.doctrines --pillar rdme`). This task is the only one that
  WRITES files — designed to be idempotent and scope-controllable so it can
  be run incrementally per-app.

  ## Usage

      mix readme.scaffold                       # all apps, all missing dirs (DRY-RUN by default)
      mix readme.scaffold --apply               # actually write the files
      mix readme.scaffold --app prismatic       # single app
      mix readme.scaffold --app prismatic --apply
      mix readme.scaffold --tree lib --max-depth 3 --apply
      mix readme.scaffold --strict-only --apply # only L1/L2 (matches doctrine STRICT level)

  ## Safety guarantees

  - **Default = dry-run** — no files written without `--apply`
  - **Idempotent** — never overwrites existing README.md (even if minimal)
  - **Templates carry `# RDME:GENERATED` marker** so audits can identify them
  - **Limited to apps/** — never generates docs/ or root-level READMEs
  - **Excludes `.rdme-exempt` subtrees**

  ## Templates

  Generated content uses `Prismatic.Readme.SourceHierarchy.generate_template/2`:

  - Title from path (snake_case → Title Case)
  - Level-appropriate purpose paragraph
  - Parent link (relative `../README.md`)
  - Child link list (existing READMEs linked, missing flagged)
  - Module list (when at L2+ in lib tree, populated via AST scan)
  - `mix readme.scaffold` provenance footer
  """

  use Mix.Task

  alias Prismatic.Readme.SourceHierarchy

  @shortdoc "Auto-generate README.md templates for missing source folders"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          app: :string,
          tree: :string,
          max_depth: :integer,
          apply: :boolean,
          strict_only: :boolean,
          force: :boolean
        ],
        aliases: [a: :app, t: :tree, m: :max_depth]
      )

    audit_opts = build_audit_opts(opts)
    missing = SourceHierarchy.missing_readmes(audit_opts)

    {strict_max, _adv_max} = SourceHierarchy.enforcement_thresholds()

    targets =
      if opts[:strict_only] do
        Enum.filter(missing, &(&1.level <= strict_max))
      else
        missing
      end
      # Sort deepest-first so parent READMEs see existing children when linking
      |> Enum.sort_by(fn e -> -length(Path.split(e.path)) end)

    apply_mode = opts[:apply] == true
    mode_label = if apply_mode, do: "APPLY", else: "DRY-RUN"

    Mix.shell().info("\n📝 README Scaffold (#{mode_label})")
    Mix.shell().info(String.duplicate("━", 60))
    Mix.shell().info("Targets: #{length(targets)} missing README(s)")

    if targets == [] do
      Mix.shell().info("✅ Nothing to scaffold — coverage is complete for the requested scope.")
    else
      written = scaffold_all(targets, apply_mode, opts[:force] == true)

      Mix.shell().info("\nResults:")
      Mix.shell().info("  Generated: #{written.generated}")
      Mix.shell().info("  Skipped (existed): #{written.skipped}")
      Mix.shell().info("  Errors: #{written.errors}")

      if not apply_mode do
        Mix.shell().info("\nDry-run only. Re-run with `--apply` to actually write the files.")
      end
    end

    Mix.shell().info(String.duplicate("━", 60))
  end

  defp build_audit_opts(opts) do
    base = []

    base =
      case opts[:app] do
        nil -> base
        app -> Keyword.put(base, :apps, [app])
      end

    base =
      case opts[:tree] do
        nil -> Keyword.put(base, :trees, [:lib])
        "lib" -> Keyword.put(base, :trees, [:lib])
        "test" -> Keyword.put(base, :trees, [:test])
        "all" -> Keyword.put(base, :trees, [:lib, :test])
        other -> Mix.raise("--tree must be one of lib|test|all (got: #{other})")
      end

    case opts[:max_depth] do
      nil -> base
      d -> Keyword.put(base, :max_depth, d)
    end
  end

  defp scaffold_all(targets, apply_mode, force) do
    Enum.reduce(targets, %{generated: 0, skipped: 0, errors: 0}, fn entry, acc ->
      result = scaffold_one(entry, apply_mode, force)
      Map.update!(acc, result, &(&1 + 1))
    end)
  end

  defp scaffold_one(entry, apply_mode, force) do
    readme_path = entry.readme_path

    cond do
      File.exists?(readme_path) and not force ->
        Mix.shell().info("  ⏭  skip (exists): #{readme_path}")
        :skipped

      apply_mode ->
        do_write(entry, readme_path)

      true ->
        Mix.shell().info("  📋 would write: #{readme_path}")
        :generated
    end
  end

  defp do_write(entry, readme_path) do
    content = SourceHierarchy.generate_template(entry)

    case File.write(readme_path, content) do
      :ok ->
        Mix.shell().info("  ✅ #{readme_path}")
        :generated

      {:error, reason} ->
        Mix.shell().error("  ❌ #{readme_path}: #{inspect(reason)}")
        :errors
    end
  end
end
