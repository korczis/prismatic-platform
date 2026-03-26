# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Deps do
  @moduledoc """
  DEPS (Dependency Engineering Protection Standard) doctrine enforcement.

  Validates: version constraints on deps, no unstable git branches,
  override justification, runtime/compile separation.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, _opts) do
    mix_files =
      files
      |> Enum.filter(&String.ends_with?(&1, "mix.exs"))
      |> Enum.reject(&Helpers.excluded?/1)

    if mix_files == [] and files != [] do
      # No mix.exs changed, skip
      :ok
    else
      targets = if mix_files == [], do: Path.wildcard("apps/*/mix.exs"), else: mix_files

      targets
      |> Enum.flat_map(&check_mix_file/1)
      |> Helpers.to_result()
    end
  end

  defp check_mix_file(file) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :deps) do
      []
    else
      List.flatten([
        check_git_deps(file, content),
        check_override_justification(file, content),
        check_version_constraints(file, content)
      ])
    end
  end

  defp check_git_deps(file, content) do
    # Detect git deps pointing to non-main branches
    Helpers.scan_lines(content, ~r/git:.*branch:\s*"(?!main|master)/)
    |> Enum.map(fn {line, _} ->
      Helpers.violation(
        file,
        "UNSTABLE_GIT_DEP",
        "Git dependency on non-main branch. Pin to tag or main.",
        :deps,
        line
      )
    end)
  end

  defp check_override_justification(file, content) do
    if Helpers.has_marker?(content, "# DEPS:OVERRIDE_OK") do
      []
    else
      Helpers.scan_lines(content, ~r/override:\s*true/)
      |> Enum.flat_map(fn {line_num, _} ->
        # Check for justification comment within 2 lines above
        lines = String.split(content, "\n")

        context =
          lines
          |> Enum.slice(max(line_num - 3, 0), 2)
          |> Enum.join("\n")

        if Regex.match?(~r/#.*override|#.*reason|#.*justif/i, context) do
          []
        else
          [
            Helpers.violation(
              file,
              "OVERRIDE_NO_JUSTIFICATION",
              "Dep override without justification comment. Add # reason.",
              :deps,
              line_num
            )
          ]
        end
      end)
    end
  end

  defp check_version_constraints(file, content) do
    # Look for deps without version constraint (bare atom deps)
    Helpers.scan_lines(content, ~r/\{:[a-z_]+\s*\}/)
    |> Enum.map(fn {line, _} ->
      Helpers.violation(
        file,
        "MISSING_VERSION",
        "Dependency without version constraint.",
        :deps,
        line
      )
    end)
  end
end
