# TACH:EXEMPT - Enforcement infrastructure
# NMND:EXEMPT - Contains pattern strings for detection
defmodule Mix.Tasks.Check.Doctrines.Nmnd do
  @moduledoc """
  NMND (No Mercy, No Doubts) doctrine enforcement.

  Detects: TODO, FIXME, HACK, XXX patterns in lib/ code,
  placeholder/stub implementations, incomplete implementations.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @forbidden_patterns [
    {~r/\bTODO\b/, "TODO", "TODO marker in production code. Implement or remove."},
    {~r/\bFIXME\b/, "FIXME", "FIXME marker in production code. Fix the issue."},
    {~r/\bHACK\b/, "HACK", "HACK marker in production code. Implement properly."},
    {~r/\bXXX\b/, "XXX", "XXX marker in production code. Resolve the issue."}
  ]

  @stub_patterns [
    {~r/raise\s+"not implemented"/, "NOT_IMPLEMENTED", "Stub implementation. Implement fully."},
    {~r/raise\s+"TODO"/, "RAISE_TODO", "raise TODO in production code. Implement."}
  ]

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, _opts) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :nmnd) or Helpers.comment_only_changes?(file) do
      []
    else
      forbidden =
        Enum.flat_map(@forbidden_patterns, fn {pattern, check_name, message} ->
          # Only check non-comment lines
          content
          |> String.split("\n")
          |> Enum.with_index(1)
          |> Enum.flat_map(fn {line, idx} ->
            trimmed = String.trim(line)

            if not String.starts_with?(trimmed, "#") and Regex.match?(pattern, line) do
              [Helpers.violation(file, check_name, message, :nmnd, idx)]
            else
              []
            end
          end)
        end)

      stubs =
        Enum.flat_map(@stub_patterns, fn {pattern, check_name, message} ->
          Helpers.scan_lines(content, pattern)
          |> Enum.map(fn {line, _} ->
            Helpers.violation(file, check_name, message, :nmnd, line)
          end)
        end)

      forbidden ++ stubs
    end
  end
end
