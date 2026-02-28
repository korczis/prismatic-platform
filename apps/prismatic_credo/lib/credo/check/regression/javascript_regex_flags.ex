defmodule Credo.Check.Regression.JavascriptRegexFlags do
  @moduledoc """
  Detects JavaScript regex flags used in Elixir regex patterns.

  ## Rationale

  JavaScript regex flags like `/g`, `/i`, `/m` are not valid in Elixir and cause
  Regex.CompileError at runtime. This was encountered during the release infrastructure
  session where `~r/\\*\\*(.+?)\\*\\*/g` caused compilation failures.

  ## Common JavaScript Flags

  - `/g` - Global (replace all matches) - NOT NEEDED in Elixir String.replace/3
  - `/i` - Case insensitive - Use `~r/pattern/i` (without slash)
  - `/m` - Multiline - Use `~r/pattern/m` (without slash)
  - `/s` - Single line (dot matches newline) - Use `~r/pattern/s` (without slash)
  - `/u` - Unicode - Use `~r/pattern/u` (without slash)
  - `/x` - Extended (ignore whitespace) - Use `~r/pattern/x` (without slash)

  ## Safe Alternatives

      # Bad - JavaScript-style flags
      ~r/\\*\\*(.+?)\\*\\*/g   # CompileError: unknown flag g
      ~r/pattern/gi            # CompileError: unknown flag i (after g)

      # Good - Elixir-style flags
      ~r/\\*\\*(.+?)\\*\\*/    # No flag needed - String.replace/3 replaces all
      ~r/pattern/i             # Case insensitive flag
      ~r/pattern/im            # Multiple flags combined

  ## Authority

  Based on session insights from 2026-02-22 release infrastructure debugging.
  Prevents Regex.CompileError that blocks compilation.

  ## Configuration

      {Credo.Check.Regression.JavascriptRegexFlags, []}
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_paths: ["test/", "config/", "garden/", "deps/", "_build/"]
  ]

  use Credo.Check,
    base_priority: :high,
    # This is an error, not warning
    category: :error,
    tags: [:regression, :prismatic, :regex, :javascript]

  alias Credo.Check.Params

  # JavaScript-specific flags that don't exist in Elixir
  # g=global, y=sticky
  @javascript_flags ["g", "y"]

  # Valid Elixir flags for reference (not used in implementation, just documentation)
  # ["i", "m", "s", "u", "x", "f", "r", "U"]

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    if should_check?(source_file.filename, exclude_paths) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths) do
    # Only check Elixir source files
    is_elixir_file = String.ends_with?(filename, [".ex", ".exs"])
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))
    is_credo_file = String.contains?(filename, "prismatic_credo/")

    is_elixir_file and not is_excluded and not is_credo_file
  end

  # Match sigil_r with flags: ~r/pattern/flags
  defp traverse({:sigil_r, meta, [_pattern, flags]} = ast, issues, issue_meta)
       when is_list(flags) do
    flags_str = List.to_string(flags)
    js_flags = find_javascript_flags(flags_str)

    if js_flags != [] do
      {ast, [issue_for(issue_meta, Keyword.get(meta, :line), flags_str, js_flags) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp find_javascript_flags(flags) do
    flags
    |> String.graphemes()
    |> Enum.filter(&(&1 in @javascript_flags))
    |> Enum.uniq()
  end

  defp issue_for(issue_meta, line_no, flags, js_flags) do
    js_flags_str = Enum.join(js_flags, ", ")

    message =
      case js_flags do
        ["g"] ->
          "JavaScript '/g' flag detected in Elixir regex. Remove '/g' - String.replace/3 replaces all matches by default."

        _ ->
          "JavaScript regex flags [#{js_flags_str}] detected in Elixir regex '#{flags}'. " <>
            "These flags don't exist in Elixir and will cause Regex.CompileError."
      end

    format_issue(
      issue_meta,
      message: message,
      trigger: "~r/pattern/#{flags}",
      line_no: line_no
    )
  end
end
