# TACH:EXEMPT - README maintenance infrastructure, not business logic
# NMND:EXEMPT - Generates template markers with intentional placeholder text
# DOCS:NO_DOC_OK - Mix.Task run/1 is standard OTP callback
# DOCS:NO_SPEC_OK - Mix.Task callback
defmodule Mix.Tasks.Readme.Refresh do
  @shortdoc "Refresh the auto-generated module index section in app READMEs"

  @moduledoc """
  Refreshes the auto-generated module index section in each app's README.md.

  Satisfies the `doctrine:readme-freshness` gate (RDME pillar `STALE_MISSING_MODULES`)
  without touching any hand-written prose.

  ## How it works

  For each umbrella app the task:

  1. Discovers all `defmodule` names via AST parsing — using the **same**
     `Helpers.discover_modules/1` function the `check.doctrines --pillar rdme`
     check uses, so the counts always match.
  2. Locates (or appends) a delimited section in the README:

         <!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
         ## Module Index
         - `App.Module`
         ...
         <!-- /RDME:MODULE-INDEX -->

  3. In dry-run mode (default) prints what would change.
     With `--apply` actually writes the files.

  The section is idempotent: if the markers already exist, only the content
  between them is replaced.  All other README content is byte-identical after
  an update — hand-written prose is never touched.

  ## Usage

      mix readme.refresh                        # all apps, dry-run
      mix readme.refresh --apply                # all apps, write files
      mix readme.refresh --app prismatic_tooling
      mix readme.refresh --app prismatic_tooling --apply

  ## Safety guarantees

  - **Default = dry-run** — nothing written without `--apply`
  - **Idempotent** — running twice produces the same result
  - **Non-destructive** — only the delimited section is replaced
  - **Stale-removed reporting** — warns about hand-written references to
    modules that no longer exist (does NOT auto-delete them)

  ## Relation to doctrine checks

  After `--apply` the RDME freshness check will no longer fire
  `STALE_MISSING_MODULES` for the refreshed apps because every current module
  is now referenced (inside backticks) in the README.

  `STALE_REMOVED_MODULES` can still fire if hand-written prose references old
  module names.  This task reports those but does not modify hand-written text.
  """

  use Mix.Task

  alias Mix.Tasks.Check.Doctrines.Helpers

  @marker_open "<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->"
  @marker_close "<!-- /RDME:MODULE-INDEX -->"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          app: :string,
          apply: :boolean
        ],
        aliases: [a: :app]
      )

    apply_mode = opts[:apply] == true
    mode_label = if apply_mode, do: "APPLY", else: "DRY-RUN"

    Mix.shell().info("\nREADME Module-Index Refresh (#{mode_label})")
    Mix.shell().info(String.duplicate("─", 60))

    app_dirs = resolve_app_dirs(opts[:app])

    results =
      Enum.map(app_dirs, fn app_dir ->
        process_app(app_dir, apply_mode)
      end)

    print_summary(results, apply_mode)
  end

  # ── App-dir resolution ─────────────────────────────────────────────────────

  defp resolve_app_dirs(nil) do
    Helpers.app_dirs()
  end

  defp resolve_app_dirs(app_name) do
    candidate = Path.join("apps", app_name)

    if File.dir?(candidate) do
      [candidate]
    else
      Mix.raise("App directory not found: #{candidate}")
    end
  end

  # ── Per-app processing ─────────────────────────────────────────────────────

  defp process_app(app_dir, apply_mode) do
    app_name = Path.basename(app_dir)
    readme_path = Path.join(app_dir, "README.md")

    # Discover modules using the SAME function the rdme check uses
    modules = Helpers.discover_modules(app_dir)

    if modules == [] do
      %{
        app: app_name,
        readme: readme_path,
        status: :skip_no_modules,
        modules_found: 0,
        has_marker: false,
        would_change: false,
        stale_removed: []
      }
    else
      case File.read(readme_path) do
        {:ok, current_content} ->
          has_marker = String.contains?(current_content, @marker_open)
          new_section = build_index_section(modules)
          new_content = inject_or_replace_section(current_content, new_section)
          would_change = new_content != current_content
          stale_removed = detect_stale_removed(current_content, modules)

          if apply_mode and would_change do
            case File.write(readme_path, new_content) do
              :ok ->
                Mix.shell().info("  updated  #{readme_path} (#{length(modules)} modules)")

                %{
                  app: app_name,
                  readme: readme_path,
                  status: :updated,
                  modules_found: length(modules),
                  has_marker: has_marker,
                  would_change: would_change,
                  stale_removed: stale_removed
                }

              {:error, reason} ->
                Mix.shell().error("  error    #{readme_path}: #{inspect(reason)}")

                %{
                  app: app_name,
                  readme: readme_path,
                  status: :error,
                  modules_found: length(modules),
                  has_marker: has_marker,
                  would_change: would_change,
                  stale_removed: stale_removed
                }
            end
          else
            if would_change do
              action = if has_marker, do: "replace section", else: "append section"

              Mix.shell().info(
                "  dry-run  #{readme_path} -- #{action}, #{length(modules)} modules, " <>
                  "would add #{count_new_lines(current_content, new_content)} lines"
              )
            else
              Mix.shell().info("  ok       #{readme_path} -- already up-to-date")
            end

            %{
              app: app_name,
              readme: readme_path,
              status: if(would_change, do: :would_update, else: :up_to_date),
              modules_found: length(modules),
              has_marker: has_marker,
              would_change: would_change,
              stale_removed: stale_removed
            }
          end

        {:error, :enoent} ->
          %{
            app: app_name,
            readme: readme_path,
            status: :skip_no_readme,
            modules_found: length(modules),
            has_marker: false,
            would_change: false,
            stale_removed: []
          }

        {:error, reason} ->
          Mix.shell().error("  error reading #{readme_path}: #{inspect(reason)}")

          %{
            app: app_name,
            readme: readme_path,
            status: :error,
            modules_found: 0,
            has_marker: false,
            would_change: false,
            stale_removed: []
          }
      end
    end
  end

  # ── Section building ───────────────────────────────────────────────────────

  defp build_index_section(modules) do
    bullet_list = Enum.map_join(modules, "\n", &"- `#{&1}`")

    IO.iodata_to_binary([
      @marker_open,
      "\n## Module Index\n\n",
      bullet_list,
      "\n",
      @marker_close
    ])
  end

  # ── Injection / replacement ────────────────────────────────────────────────

  defp inject_or_replace_section(content, new_section) do
    if String.contains?(content, @marker_open) do
      replace_between_markers(content, new_section)
    else
      append_section(content, new_section)
    end
  end

  # Replace everything between (and including) the open/close markers.
  defp replace_between_markers(content, new_section) do
    # Split at the open marker, then at the close marker on the tail half.
    case String.split(content, @marker_open, parts: 2) do
      [before, after_open] ->
        case String.split(after_open, @marker_close, parts: 2) do
          [_between, after_close] ->
            before <> new_section <> after_close

          _ ->
            # Malformed: open marker without close — just append
            append_section(content, new_section)
        end

      _ ->
        append_section(content, new_section)
    end
  end

  defp append_section(content, new_section) do
    trimmed = String.trim_trailing(content)
    trimmed <> "\n\n" <> new_section <> "\n"
  end

  # ── Stale-removed detection (reporting only) ───────────────────────────────

  # Mirrors the regex used in Mix.Tasks.Check.Doctrines.Rdme.extract_modules_from_readme/1
  # but excludes our own auto-generated section so we report only hand-written references.
  defp detect_stale_removed(readme_content, actual_modules) do
    # Strip our own auto-generated section before checking — we don't want
    # to report our own entries as stale even in dry-run mode.
    prose_content =
      case String.split(readme_content, @marker_open, parts: 2) do
        [before, after_open] ->
          case String.split(after_open, @marker_close, parts: 2) do
            [_section, tail] -> before <> tail
            _ -> before
          end

        _ ->
          readme_content
      end

    backtick_modules =
      Regex.scan(~r/`([A-Z][A-Za-z0-9]*(?:\.[A-Z][A-Za-z0-9]*)+)`/, prose_content)
      |> Enum.map(fn [_, mod] -> mod end)

    header_modules =
      Regex.scan(~r/(?:^|\s)([A-Z][A-Za-z0-9]*(?:\.[A-Z][A-Za-z0-9]*)+)/, prose_content)
      |> Enum.map(fn [_, mod] -> mod end)

    readme_modules =
      (backtick_modules ++ header_modules)
      |> Enum.uniq()
      |> Enum.sort()

    readme_modules -- actual_modules
  end

  # ── Helpers ────────────────────────────────────────────────────────────────

  defp count_new_lines(old_content, new_content) do
    old_line_count = old_content |> String.split("\n") |> length()
    new_line_count = new_content |> String.split("\n") |> length()
    max(0, new_line_count - old_line_count)
  end

  # ── Summary table ──────────────────────────────────────────────────────────

  defp print_summary(results, apply_mode) do
    Mix.shell().info("\n" <> String.duplicate("─", 60))
    Mix.shell().info("Summary")
    Mix.shell().info(String.duplicate("─", 60))

    col_app = 30
    col_mods = 8
    col_marker = 8
    col_status = 14

    header =
      String.pad_trailing("App", col_app) <>
        String.pad_leading("Modules", col_mods) <>
        String.pad_leading("Marker", col_marker) <>
        String.pad_leading("Status", col_status)

    Mix.shell().info(header)
    Mix.shell().info(String.duplicate("─", col_app + col_mods + col_marker + col_status))

    Enum.each(results, fn r ->
      app_col = String.pad_trailing(r.app, col_app)
      mods_col = String.pad_leading(to_string(r.modules_found), col_mods)
      marker_col = String.pad_leading(if(r.has_marker, do: "yes", else: "no"), col_marker)
      status_col = String.pad_leading(format_status(r.status), col_status)
      Mix.shell().info(IO.iodata_to_binary([app_col, mods_col, marker_col, status_col]))

      if r.stale_removed != [] do
        sample = r.stale_removed |> Enum.take(5) |> Enum.join(", ")

        rest =
          if length(r.stale_removed) > 5, do: " (+#{length(r.stale_removed) - 5} more)", else: ""

        Mix.shell().info(
          IO.iodata_to_binary([
            "    WARN stale hand-written references (#{length(r.stale_removed)} modules): ",
            sample,
            rest
          ])
        )
      end
    end)

    Mix.shell().info(String.duplicate("─", col_app + col_mods + col_marker + col_status))

    updated = Enum.count(results, &(&1.status in [:updated, :would_update]))
    up_to_date = Enum.count(results, &(&1.status == :up_to_date))
    skipped = Enum.count(results, &(&1.status in [:skip_no_modules, :skip_no_readme]))
    errors = Enum.count(results, &(&1.status == :error))
    stale_warn = Enum.count(results, &(&1.stale_removed != []))

    verb = if apply_mode, do: "Updated", else: "Would update"

    Mix.shell().info(
      "#{verb}: #{updated} | Up-to-date: #{up_to_date} | Skipped: #{skipped} | Errors: #{errors}"
    )

    if stale_warn > 0 do
      Mix.shell().info(
        "Stale-removed warnings: #{stale_warn} app(s) have hand-written references " <>
          "to modules that no longer exist. These are reported above but NOT auto-removed."
      )
    end

    if not apply_mode and updated > 0 do
      Mix.shell().info("\nDry-run only. Re-run with --apply to write changes.")
    end
  end

  defp format_status(:updated), do: "updated"
  defp format_status(:would_update), do: "would update"
  defp format_status(:up_to_date), do: "up-to-date"
  defp format_status(:skip_no_modules), do: "skip (no modules)"
  defp format_status(:skip_no_readme), do: "skip (no README)"
  defp format_status(:error), do: "ERROR"
end
