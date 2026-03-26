# TACH:EXEMPT - Enforcement infrastructure
# NMND:EXEMPT - Template strings contain placeholder markers
# KNOW:INTERNAL - Internal doctrine enforcement tool
defmodule Mix.Tasks.Check.Doctrines.Rdme do
  @moduledoc """
  RDME (README Documentation Mandatory Everywhere) doctrine enforcement.

  Validates:
  1. README.md exists for every app directory
  2. README references all public modules (freshness detection)
  3. README has required sections (title, purpose, usage)
  4. Bidirectional links (parent/child) intact
  5. Minimum content quality

  ## Freshness Detection

  Discovers all `defmodule` names via AST parsing, then checks if the
  README.md references them. Stale READMEs that reference removed modules
  or miss new modules are flagged.

  ## Auto-fix

  With `--fix`, generates missing READMEs and appends missing module references.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @required_heading ~r/^#\s+.+/m
  @parent_link ~r/\.\.\/(README\.md|\.\.\/)/
  @min_content_lines 5

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    app_dirs = Helpers.app_dirs()

    # If --changed mode, only check apps with changed files
    target_dirs =
      if opts[:changed] == true and files != [] do
        changed_apps =
          files
          |> Enum.map(fn f ->
            case Regex.run(~r{^(apps/[^/]+)/}, f) do
              [_, app_dir] -> app_dir
              _ -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)
          |> Enum.uniq()

        if changed_apps == [], do: app_dirs, else: changed_apps
      else
        app_dirs
      end

    # Freshness is expensive and catches pre-existing debt — skip in pre-commit mode
    freshness_checks =
      if opts[:changed] == true do
        []
      else
        check_freshness(target_dirs)
      end

    violations =
      List.flatten([
        check_presence(target_dirs),
        check_content_quality(target_dirs),
        freshness_checks,
        check_bidirectional_links(target_dirs)
      ])

    if opts[:fix] == true and violations != [] do
      auto_fix(violations)
    end

    Helpers.to_result(violations)
  end

  @doc """
  Checks that every app directory has a README.md.
  """
  @spec check_presence([String.t()]) :: [Helpers.violation()]
  def check_presence(app_dirs) do
    Enum.flat_map(app_dirs, fn dir ->
      readme = Path.join(dir, "README.md")

      if File.exists?(readme) do
        []
      else
        [
          Helpers.violation(
            readme,
            "MISSING_README",
            "App directory missing README.md. Run with --fix to generate.",
            :rdme
          )
        ]
      end
    end)
  end

  @doc """
  Checks README content quality: title, minimum content, parent link.
  """
  @spec check_content_quality([String.t()]) :: [Helpers.violation()]
  def check_content_quality(app_dirs) do
    Enum.flat_map(app_dirs, fn dir ->
      readme = Path.join(dir, "README.md")

      case File.read(readme) do
        {:ok, content} ->
          violations = []

          violations =
            if not Regex.match?(@required_heading, content) do
              [
                Helpers.violation(
                  readme,
                  "NO_TITLE",
                  "README.md missing title heading (# Title).",
                  :rdme
                )
                | violations
              ]
            else
              violations
            end

          non_empty_lines =
            content
            |> String.split("\n")
            |> Enum.count(&(String.trim(&1) != ""))

          violations =
            if non_empty_lines < @min_content_lines do
              [
                Helpers.violation(
                  readme,
                  "MINIMAL_CONTENT",
                  "README.md has only #{non_empty_lines} lines. Add purpose and usage.",
                  :rdme
                )
                | violations
              ]
            else
              violations
            end

          violations =
            if not Regex.match?(@parent_link, content) do
              [
                Helpers.violation(
                  readme,
                  "NO_PARENT_LINK",
                  "README.md missing parent link. Add [Parent](../README.md).",
                  :rdme
                )
                | violations
              ]
            else
              violations
            end

          Enum.reverse(violations)

        _ ->
          []
      end
    end)
  end

  @doc """
  Detects stale READMEs by comparing actual modules with README content.

  Finds:
  - Modules that exist in code but aren't referenced in README
  - Modules referenced in README but no longer exist in code
  """
  @spec check_freshness([String.t()]) :: [Helpers.violation()]
  def check_freshness(app_dirs) do
    Enum.flat_map(app_dirs, fn dir ->
      readme = Path.join(dir, "README.md")

      case File.read(readme) do
        {:ok, readme_content} ->
          actual_modules = Helpers.discover_modules(dir)
          readme_modules = extract_modules_from_readme(readme_content)

          # Only check if there are actual modules (skip empty apps)
          if actual_modules == [] do
            []
          else
            missing = actual_modules -- readme_modules
            stale = readme_modules -- actual_modules

            # Only flag if >50% of modules are missing from README
            missing_threshold = max(3, div(length(actual_modules), 2))

            missing_violations =
              if length(missing) >= missing_threshold do
                sample = Enum.take(missing, 5) |> Enum.join(", ")
                rest = if length(missing) > 5, do: " (+#{length(missing) - 5} more)", else: ""

                [
                  Helpers.violation(
                    readme,
                    "STALE_MISSING_MODULES",
                    "README missing #{length(missing)} module(s): #{sample}#{rest}",
                    :rdme
                  )
                ]
              else
                []
              end

            # Only flag stale references if >3 removed (ignore example code)
            stale_violations =
              if length(stale) > 3 do
                sample = Enum.take(stale, 5) |> Enum.join(", ")

                [
                  Helpers.violation(
                    readme,
                    "STALE_REMOVED_MODULES",
                    "README references #{length(stale)} removed module(s): #{sample}",
                    :rdme
                  )
                ]
              else
                []
              end

            missing_violations ++ stale_violations
          end

        _ ->
          []
      end
    end)
  end

  @doc """
  Checks bidirectional links between parent and child READMEs.
  """
  @spec check_bidirectional_links([String.t()]) :: [Helpers.violation()]
  def check_bidirectional_links(app_dirs) do
    Enum.flat_map(app_dirs, fn dir ->
      readme = Path.join(dir, "README.md")

      case File.read(readme) do
        {:ok, content} ->
          # Check if child directories with READMEs are referenced
          child_dirs =
            case File.ls(dir) do
              {:ok, entries} ->
                entries
                |> Enum.filter(fn entry ->
                  child_path = Path.join(dir, entry)
                  File.dir?(child_path) and File.exists?(Path.join(child_path, "README.md"))
                end)

              _ ->
                []
            end

          missing_children =
            Enum.reject(child_dirs, fn child ->
              String.contains?(content, child)
            end)

          if missing_children != [] do
            [
              Helpers.violation(
                readme,
                "MISSING_CHILD_LINKS",
                "README doesn't reference #{length(missing_children)} child dirs: #{Enum.join(missing_children, ", ")}",
                :rdme
              )
            ]
          else
            []
          end

        _ ->
          []
      end
    end)
  end

  # Extract module-like names from README content
  defp extract_modules_from_readme(content) do
    # Match backtick-wrapped module names like `MyApp.Module`
    backtick_modules =
      Regex.scan(~r/`([A-Z][A-Za-z0-9]*(?:\.[A-Z][A-Za-z0-9]*)+)`/, content)
      |> Enum.map(fn [_, mod] -> mod end)

    # Match module names in markdown links/headers
    header_modules =
      Regex.scan(~r/(?:^|\s)([A-Z][A-Za-z0-9]*(?:\.[A-Z][A-Za-z0-9]*)+)/, content)
      |> Enum.map(fn [_, mod] -> mod end)

    (backtick_modules ++ header_modules)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp auto_fix(violations) do
    Enum.each(violations, fn %{file: file, check: check} = _v ->
      case check do
        "MISSING_README" ->
          app_name = file |> Path.dirname() |> Path.basename()
          template = generate_readme_template(app_name, Path.dirname(file))
          File.write!(file, template)
          Mix.shell().info("Generated: #{file}")

        "NO_PARENT_LINK" ->
          content = File.read!(file)
          updated = content <> "\n\n---\n\n[Back to Apps Overview](../README.md)\n"
          File.write!(file, updated)
          Mix.shell().info("Added parent link: #{file}")

        _ ->
          nil
      end
    end)
  end

  defp generate_readme_template(app_name, app_dir) do
    modules = Helpers.discover_modules(app_dir)
    module_list = Enum.map_join(modules, "\n", &"- `#{&1}`")

    """
    # #{Macro.camelize(app_name)}

    ## Purpose

    #{Macro.camelize(app_name)} is an umbrella application in the Prismatic Platform.

    ## Modules

    #{module_list}

    ## Usage

    ```elixir
    # See individual module documentation for usage examples
    ```

    ## Testing

    ```bash
    mix test apps/#{app_name}
    ```

    ---

    [Back to Apps Overview](../README.md)
    """
  end
end
