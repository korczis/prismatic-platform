defmodule Mix.Tasks.Quality.StandardizeMix do
  @moduledoc """
  Standardizes all mix.exs files across umbrella apps.

  Applies mechanical transformations to bring mix.exs files into compliance
  with the Universal App Quality Standard. Uses string-level operations
  (never eval) to safely modify project configurations.

  ## Usage

      mix quality.standardize_mix              # Dry-run (default), show changes
      mix quality.standardize_mix --apply      # Actually write changes
      mix quality.standardize_mix --app myapp  # Only standardize one app

  ## Transformations Applied

  1. **Elixir version** - Updates `elixir: "~> X.XX"` to `elixir: "~> 1.19"`
  2. **warnings_as_errors** - Adds `elixirc_options: [warnings_as_errors: true]` if missing
  3. **Dialyzer config** - Adds `dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}]` if missing
  4. **Test coverage** - Adds `test_coverage: [tool: ExCoveralls]` if missing

  ## What it does NOT do

  - Does NOT add or modify aliases (too many project-specific variations)
  - Does NOT add dependencies
  - Does NOT modify application/0 or deps/0 functions
  - Does NOT use Code.eval_string or any eval mechanism

  ## Safety

  - `--dry-run` is the default behavior (shows diff without writing)
  - `--apply` must be explicitly passed to write files
  - Original content is shown as diff for review before writing
  - Only modifies the `project/0` function's return list
  """

  use Mix.Task

  @shortdoc "Standardize mix.exs files across all umbrella apps"

  @target_elixir_version "1.19"

  @type transformation :: %{
          name: String.t(),
          applied: boolean(),
          description: String.t()
        }

  @type app_changes :: %{
          app: String.t(),
          path: String.t(),
          original: String.t(),
          modified: String.t(),
          transformations: list(transformation()),
          changed: boolean()
        }

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _remaining, _errors} =
      OptionParser.parse(args,
        strict: [
          apply: :boolean,
          app: :string,
          help: :boolean
        ]
      )

    if Keyword.get(opts, :help, false) do
      Mix.shell().info(@moduledoc)
      :ok
    else
      run_standardization(opts)
    end
  end

  @spec run_standardization(keyword()) :: :ok
  defp run_standardization(opts) do
    apply_mode = Keyword.get(opts, :apply, false)
    app_filter = Keyword.get(opts, :app)

    apps = find_umbrella_apps(app_filter)

    if apply_mode do
      Mix.shell().info("\n  mix.exs Standardization (APPLY MODE)\n")
    else
      Mix.shell().info("\n  mix.exs Standardization (DRY-RUN MODE)\n")
      Mix.shell().info("  Use --apply to write changes.\n")
    end

    results =
      apps
      |> Enum.map(&analyze_app/1)
      |> Enum.sort_by(& &1.app)

    changed_results = Enum.filter(results, & &1.changed)
    unchanged_results = Enum.filter(results, &(not &1.changed))

    if length(changed_results) > 0 do
      Enum.each(changed_results, fn result ->
        print_app_changes(result)

        if apply_mode do
          write_changes(result)
        end
      end)
    end

    print_summary(changed_results, unchanged_results, apply_mode)
    :ok
  end

  @spec find_umbrella_apps(String.t() | nil) :: list(String.t())
  defp find_umbrella_apps(nil) do
    apps_dir = Path.join(Mix.Project.config()[:apps_path] || "apps", "")

    apps_dir
    |> Path.join("*")
    |> Path.wildcard()
    |> Enum.filter(&File.dir?/1)
    |> Enum.filter(fn path -> File.exists?(Path.join(path, "mix.exs")) end)
    |> Enum.sort()
  end

  defp find_umbrella_apps(app_name) do
    apps_dir = Mix.Project.config()[:apps_path] || "apps"
    path = Path.join(apps_dir, app_name)

    if File.dir?(path) and File.exists?(Path.join(path, "mix.exs")) do
      [path]
    else
      Mix.shell().error("App not found: #{app_name}")
      []
    end
  end

  @spec analyze_app(String.t()) :: app_changes()
  defp analyze_app(app_path) do
    app_name = Path.basename(app_path)
    mix_exs_path = Path.join(app_path, "mix.exs")

    case File.read(mix_exs_path) do
      {:ok, original} ->
        {modified, transformations} = apply_transformations(original)

        %{
          app: app_name,
          path: mix_exs_path,
          original: original,
          modified: modified,
          transformations: transformations,
          changed: original != modified
        }

      {:error, reason} ->
        Mix.shell().error("Cannot read #{mix_exs_path}: #{inspect(reason)}")

        %{
          app: app_name,
          path: mix_exs_path,
          original: "",
          modified: "",
          transformations: [],
          changed: false
        }
    end
  end

  @spec apply_transformations(String.t()) :: {String.t(), list(transformation())}
  defp apply_transformations(content) do
    {content, t1} = transform_elixir_version(content)
    {content, t2} = transform_warnings_as_errors(content)
    {content, t3} = transform_dialyzer_config(content)
    {content, t4} = transform_test_coverage(content)

    {content, [t1, t2, t3, t4]}
  end

  @spec transform_elixir_version(String.t()) :: {String.t(), transformation()}
  defp transform_elixir_version(content) do
    pattern = ~r/elixir:\s*"~>\s*\d+\.\d+"/

    if Regex.match?(pattern, content) do
      current_match = Regex.run(pattern, content) |> List.first()

      if String.contains?(current_match, @target_elixir_version) do
        {content,
         %{
           name: "elixir_version",
           applied: false,
           description: "Already ~> #{@target_elixir_version}"
         }}
      else
        new_content = Regex.replace(pattern, content, ~s(elixir: "~> #{@target_elixir_version}"))

        {new_content,
         %{
           name: "elixir_version",
           applied: true,
           description: "Updated to ~> #{@target_elixir_version} (was: #{current_match})"
         }}
      end
    else
      {content,
       %{
         name: "elixir_version",
         applied: false,
         description: "No elixir version found in project/0"
       }}
    end
  end

  @spec transform_warnings_as_errors(String.t()) :: {String.t(), transformation()}
  defp transform_warnings_as_errors(content) do
    if Regex.match?(~r/elixirc_options:\s*\[.*warnings_as_errors:\s*true/, content) do
      {content, %{name: "warnings_as_errors", applied: false, description: "Already present"}}
    else
      case inject_project_key(
             content,
             "elixirc_options: [warnings_as_errors: true]",
             "start_permanent"
           ) do
        {:ok, new_content} ->
          {new_content,
           %{
             name: "warnings_as_errors",
             applied: true,
             description: "Added elixirc_options: [warnings_as_errors: true]"
           }}

        {:error, reason} ->
          {content,
           %{
             name: "warnings_as_errors",
             applied: false,
             description: "Could not inject: #{reason}"
           }}
      end
    end
  end

  @spec transform_dialyzer_config(String.t()) :: {String.t(), transformation()}
  defp transform_dialyzer_config(content) do
    if Regex.match?(~r/dialyzer:\s*\[/, content) do
      {content, %{name: "dialyzer_config", applied: false, description: "Already present"}}
    else
      dialyzer_value = ~s(dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}])

      case inject_project_key(content, dialyzer_value, "deps") do
        {:ok, new_content} ->
          {new_content,
           %{
             name: "dialyzer_config",
             applied: true,
             description: "Added dialyzer PLT configuration"
           }}

        {:error, reason} ->
          {content,
           %{
             name: "dialyzer_config",
             applied: false,
             description: "Could not inject: #{reason}"
           }}
      end
    end
  end

  @spec transform_test_coverage(String.t()) :: {String.t(), transformation()}
  defp transform_test_coverage(content) do
    if Regex.match?(~r/test_coverage:\s*\[/, content) do
      {content, %{name: "test_coverage", applied: false, description: "Already present"}}
    else
      coverage_value = "test_coverage: [tool: ExCoveralls]"

      case inject_project_key(content, coverage_value, "deps") do
        {:ok, new_content} ->
          {new_content,
           %{
             name: "test_coverage",
             applied: true,
             description: "Added test_coverage: [tool: ExCoveralls]"
           }}

        {:error, reason} ->
          {content,
           %{
             name: "test_coverage",
             applied: false,
             description: "Could not inject: #{reason}"
           }}
      end
    end
  end

  # Injects a new key-value pair into the project/0 function's list.
  # Finds the `anchor_key` line (e.g., "deps" or "start_permanent")
  # and inserts the new line before it.
  #
  # This function works by finding a line containing the anchor key
  # within the `def project do ... end` block and inserting the new
  # config line with matching indentation just before that anchor line.
  @spec inject_project_key(String.t(), String.t(), String.t()) ::
          {:ok, String.t()} | {:error, String.t()}
  defp inject_project_key(content, new_key_value, anchor_key) do
    lines = String.split(content, "\n")

    # Find the project/0 function boundaries
    project_start =
      Enum.find_index(lines, fn line ->
        Regex.match?(~r/^\s*def\s+project\b/, line)
      end)

    if project_start == nil do
      {:error, "Could not find def project"}
    else
      # Find anchor line within project function
      anchor_index =
        lines
        |> Enum.with_index()
        |> Enum.find_index(fn {line, idx} ->
          idx > project_start and
            Regex.match?(~r/^\s+#{Regex.escape(anchor_key)}[\s:(\[]/, line)
        end)

      if anchor_index == nil do
        # Try alternative: find any line with the anchor key after project_start
        alt_anchor =
          lines
          |> Enum.with_index()
          |> Enum.find(fn {line, idx} ->
            idx > project_start and String.contains?(line, "#{anchor_key}:")
          end)

        case alt_anchor do
          {anchor_line, _line_idx} ->
            # Determine indentation from the anchor line
            indent = detect_indentation(anchor_line)
            new_line = "#{indent}#{new_key_value},"
            inject_before_line(content, anchor_line, new_line)

          nil ->
            {:error, "Could not find anchor key '#{anchor_key}' in project/0"}
        end
      else
        {anchor_line, _original_idx} = Enum.at(Enum.with_index(lines), anchor_index)
        # This path uses the indexed tuple, extract actual line
        actual_anchor_line = Enum.at(lines, anchor_index)
        indent = detect_indentation(actual_anchor_line || anchor_line)
        new_line = "#{indent}#{new_key_value},"
        inject_before_line(content, actual_anchor_line || anchor_line, new_line)
      end
    end
  end

  # Injects `new_line` immediately before the first occurrence of `target_line`
  # in the content string.
  @spec inject_before_line(String.t(), String.t(), String.t()) ::
          {:ok, String.t()} | {:error, String.t()}
  defp inject_before_line(content, target_line, new_line) do
    trimmed_target = String.trim_trailing(target_line)

    if String.contains?(content, trimmed_target) do
      new_content =
        String.replace(content, trimmed_target, "#{new_line}\n#{trimmed_target}", global: false)

      {:ok, new_content}
    else
      {:error, "Target line not found for injection"}
    end
  end

  # Detects the leading whitespace indentation of a line.
  @spec detect_indentation(String.t()) :: String.t()
  defp detect_indentation(line) do
    case Regex.run(~r/^(\s+)/, line) do
      [_, indent] -> indent
      _ -> "      "
    end
  end

  @spec print_app_changes(app_changes()) :: :ok
  defp print_app_changes(result) do
    Mix.shell().info("  #{result.app} (#{result.path})")
    Mix.shell().info("  " <> String.duplicate("-", 60))

    Enum.each(result.transformations, fn t ->
      status = if t.applied, do: "[CHANGE]", else: "[  OK  ]"
      Mix.shell().info("    #{status} #{t.name}: #{t.description}")
    end)

    applied_count = Enum.count(result.transformations, & &1.applied)

    if applied_count > 0 do
      print_diff(result.original, result.modified)
    end

    Mix.shell().info("")
    :ok
  end

  @spec print_diff(String.t(), String.t()) :: :ok
  defp print_diff(original, modified) do
    orig_lines = String.split(original, "\n")
    mod_lines = String.split(modified, "\n")

    # Find lines unique to modified (added) and unique to original (removed)
    orig_set = MapSet.new(orig_lines |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == "")))
    mod_set = MapSet.new(mod_lines |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == "")))

    added = MapSet.difference(mod_set, orig_set)
    removed = MapSet.difference(orig_set, mod_set)

    # Only show the truly new and removed lines (not just shifted ones)
    if MapSet.size(added) > 0 or MapSet.size(removed) > 0 do
      Mix.shell().info("\n    Changes:")

      removed
      |> MapSet.to_list()
      |> Enum.sort()
      |> Enum.each(fn line ->
        Mix.shell().info("    - #{line}")
      end)

      added
      |> MapSet.to_list()
      |> Enum.sort()
      |> Enum.each(fn line ->
        Mix.shell().info("    + #{line}")
      end)
    end

    :ok
  end

  @spec write_changes(app_changes()) :: :ok
  defp write_changes(result) do
    if result.changed do
      case File.write(result.path, result.modified) do
        :ok ->
          applied = Enum.count(result.transformations, & &1.applied)
          Mix.shell().info("    >> Written #{applied} change(s) to #{result.path}")

        {:error, reason} ->
          Mix.shell().error("    >> FAILED to write #{result.path}: #{inspect(reason)}")
      end
    end

    :ok
  end

  @spec print_summary(list(app_changes()), list(app_changes()), boolean()) :: :ok
  defp print_summary(changed, unchanged, apply_mode) do
    total = length(changed) + length(unchanged)

    total_transformations =
      changed
      |> Enum.flat_map(& &1.transformations)
      |> Enum.count(& &1.applied)

    Mix.shell().info("  " <> String.duplicate("=", 50))
    Mix.shell().info("  Summary")
    Mix.shell().info("  " <> String.duplicate("=", 50))
    Mix.shell().info("  Total apps scanned:      #{total}")
    Mix.shell().info("  Already compliant:       #{length(unchanged)}")
    Mix.shell().info("  Needs changes:           #{length(changed)}")
    Mix.shell().info("  Total transformations:   #{total_transformations}")

    if apply_mode do
      Mix.shell().info("  Mode:                    APPLY (changes written)")
    else
      Mix.shell().info("  Mode:                    DRY-RUN (no files modified)")

      if length(changed) > 0 do
        Mix.shell().info("\n  Run with --apply to write changes.")
      end
    end

    # Show per-transformation stats
    if total > 0 do
      all_transformations =
        (changed ++ unchanged)
        |> Enum.flat_map(& &1.transformations)

      Mix.shell().info("\n  Per-Transformation Breakdown:")

      ["elixir_version", "warnings_as_errors", "dialyzer_config", "test_coverage"]
      |> Enum.each(fn name ->
        relevant = Enum.filter(all_transformations, fn t -> t.name == name end)
        applied = Enum.count(relevant, & &1.applied)
        already_ok = Enum.count(relevant, &(not &1.applied))
        label = String.pad_trailing(name, 22)
        Mix.shell().info("    #{label} #{already_ok} OK, #{applied} to fix")
      end)
    end

    Mix.shell().info("")
    :ok
  end
end
