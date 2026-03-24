# TACH:EXEMPT - Enforcement infrastructure
# NWB:EXEMPT - Contains pattern strings for detection
defmodule Mix.Tasks.Check.Doctrines.Nwb do
  @moduledoc """
  NWB (No Way Back) doctrine enforcement.

  Detects: backwards compatibility shims, deprecated re-exports,
  rollback patterns, temporary workarounds.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @patterns [
    {~r/# (?:deprecated|backwards.?compat|legacy.?support|rollback)/i, "BACKWARDS_COMPAT",
     "Backwards compatibility code detected. NWB requires permanent solutions.",
     "NWB:COMPAT_OK"},
    {~r/defdelegate.*#.*deprecated/i, "DEPRECATED_DELEGATE",
     "Deprecated delegate. Remove and update callers.",
     "NWB:DELEGATE_OK"},
    {~r/@deprecated/, "DEPRECATED_ATTR",
     "@deprecated attribute. Remove deprecated code entirely.",
     "NWB:DEPRECATED_OK"},
    {~r/# temporary|# workaround|# compat shim/i, "TEMP_WORKAROUND",
     "Temporary workaround comment. Implement permanent solution.",
     "NWB:TEMP_OK"}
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

    if Helpers.exempt?(content, file, :nwb) or Helpers.comment_only_changes?(file) do
      []
    else
      Enum.flat_map(@patterns, fn {pattern, check_name, message, marker} ->
        if Helpers.has_marker?(content, "# #{marker}") do
          []
        else
          Helpers.scan_lines(content, pattern)
          |> Enum.map(fn {line, _} ->
            Helpers.violation(file, check_name, message, :nwb, line)
          end)
        end
      end)
    end
  end
end
