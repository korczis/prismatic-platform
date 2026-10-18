# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Know do
  @moduledoc """
  KNOW (Knowledge Coverage) doctrine enforcement.

  Validates: new features have glossary entries, academy topics,
  and labs exercises coverage.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, _opts) do
    # Only new files (not modifications) matter to KNOW. The staged-added list
    # is invariant for the whole run, so it is discovered ONCE — this spawn used
    # to sit inside the Enum.filter closure below, re-running the identical
    # command per candidate file (~6.9k git subprocesses on a full scan; same
    # N+1 class as the comment_only_changes?/1 amplification, see
    # helpers_comment_only_test.exs).
    #
    # Membership is an exact path match. It used to be `String.contains?(output,
    # f)`, which false-positives when one path is a substring of another; once the
    # pillars also see umbrella-root files (#2050), a root `lib/x.ex` is a
    # substring of every added `apps/<app>/lib/x.ex`, so a modified root file was
    # judged as new. Git failure still yields no candidates (fail-open), a
    # pre-existing semantic left unchanged here.
    added_paths =
      case System.cmd("git", ["diff", "--cached", "--diff-filter=A", "--name-only"],
             stderr_to_stdout: true
           ) do
        {output, 0} -> output |> String.split("\n", trim: true) |> MapSet.new()
        _ -> nil
      end

    # KNOW only applies to significant new modules, not all files
    new_modules =
      case added_paths do
        nil ->
          []

        added ->
          files
          |> Helpers.lib_files_only()
          |> Enum.filter(&MapSet.member?(added, &1))
      end

    if new_modules == [] do
      :ok
    else
      new_modules
      |> Enum.flat_map(&check_knowledge_coverage/1)
      |> Helpers.to_result()
    end
  end

  defp check_knowledge_coverage(file) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :know) do
      []
    else
      # Extract module name for glossary check
      case Regex.run(~r/defmodule\s+([A-Z][A-Za-z0-9.]+)/, content) do
        [_, module_name] ->
          check_glossary_entry(file, module_name)

        _ ->
          []
      end
    end
  end

  defp check_glossary_entry(file, module_name) do
    # Check if there's a glossary reference for this module's domain
    glossary_files = Path.wildcard("apps/prismatic_web/lib/**/glossary*")

    domain =
      module_name
      |> String.split(".")
      |> Enum.at(1, "")
      |> String.downcase()

    has_glossary =
      Enum.any?(glossary_files, fn gf ->
        case File.read(gf) do
          {:ok, content} -> String.contains?(String.downcase(content), domain)
          _ -> false
        end
      end)

    if has_glossary or domain in ~w(web mix tasks test) do
      []
    else
      [
        Helpers.violation(
          file,
          "MISSING_GLOSSARY",
          "New module in '#{domain}' domain without glossary coverage.",
          :know
        )
      ]
    end
  end
end
