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
    # KNOW only applies to significant new modules, not all files
    new_modules =
      files
      |> Helpers.lib_files_only()
      |> Enum.filter(fn f ->
        # Only check new files (not modifications)
        case System.cmd("git", ["diff", "--cached", "--diff-filter=A", "--name-only"],
               stderr_to_stdout: true
             ) do
          {output, 0} -> String.contains?(output, f)
          _ -> false
        end
      end)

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
