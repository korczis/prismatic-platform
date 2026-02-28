defmodule Credo.Check.Regression.ForbiddenPlaceholderComment do
  @moduledoc """
  Detects forbidden placeholder comments: FIXME, HACK, WORKAROUND, XXX, PLACEHOLDER, STUB, MOCK.

  ## Rationale

  The NO MERCY, NO DOUBTS doctrine forbids placeholder markers that indicate incomplete
  or substandard code. Issues must be fixed immediately, not marked for later.

  - `# FIXME` - Known issue not addressed. Fix it now.
  - `# HACK` - Non-standard solution. Replace with proper implementation.
  - `# WORKAROUND` - Temporary fix. Implement the real solution.
  - `# XXX` - Attention-needed marker. Address the concern.
  - `# PLACEHOLDER` - Placeholder code. Replace with real implementation.
  - `# STUB` - Stub marker. Implement fully.
  - `# MOCK` - Mock marker. Use proper dependency injection.

  ## Note on TODOs

  TODO comments are handled separately by `Credo.Check.Regression.TodoWithoutTicket`
  which enforces ticket references. This check covers all other forbidden markers.

  ## Example

      # Bad
      # FIXME: this breaks with empty input
      # HACK: workaround for upstream bug
      # XXX: need to revisit this logic

      # Good - fix the issue instead of marking it
      def process(input) when input == "", do: {:error, :empty_input}
      def process(input), do: {:ok, transform(input)}

  ## Configuration

      {Credo.Check.Regression.ForbiddenPlaceholderComment, []}
  """

  @explanation [check: @moduledoc]
  @default_params [
    forbidden_markers: ~w(FIXME HACK WORKAROUND XXX PLACEHOLDER STUB MOCK),
    exclude_paths: ["config/", "garden/", "deps/", "_build/"]
  ]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)
    forbidden_markers = Params.get(params, :forbidden_markers, @default_params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    if should_check?(source_file.filename, exclude_paths) do
      pattern = build_pattern(forbidden_markers)

      source_file
      |> SourceFile.lines()
      |> Enum.reduce([], fn {line_no, line_text}, issues ->
        if has_forbidden_marker?(line_text, pattern) do
          marker = extract_marker(line_text, forbidden_markers)
          [issue_for(issue_meta, line_no, marker) | issues]
        else
          issues
        end
      end)
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths) do
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))

    # Exclude quality tooling and Credo checks (they reference these patterns in docs/detection)
    is_quality_tool =
      String.contains?(filename, "mix/tasks/quality/") or
        String.contains?(filename, "prismatic_credo/")

    not is_excluded and not is_quality_tool
  end

  defp build_pattern(markers) do
    joined = Enum.join(markers, "|")
    Regex.compile!("#\\s*(#{joined})\\b", "i")
  end

  defp has_forbidden_marker?(line, pattern) when is_binary(line) do
    # Must be a comment line (starts with # after whitespace)
    is_comment = Regex.match?(~r/^\s*#/, line)

    # Skip if it's in a string, moduledoc, doc, or regex pattern
    is_meta_context =
      String.contains?(line, "~r/") or
        String.contains?(line, "~r{") or
        String.contains?(line, "Regex.") or
        String.contains?(line, "String.contains?") or
        Regex.match?(~r/^\s*@(moduledoc|doc)/, line) or
        String.contains?(line, "\"# ") or
        String.contains?(line, "\"\"\"")

    is_comment and Regex.match?(pattern, line) and not is_meta_context
  end

  defp has_forbidden_marker?(_, _), do: false

  defp extract_marker(line, markers) do
    Enum.find(markers, "UNKNOWN", fn marker ->
      pattern = Regex.compile!("#\\s*#{marker}\\b", "i")
      Regex.match?(pattern, line)
    end)
  end

  defp issue_for(issue_meta, line_no, marker) do
    format_issue(
      issue_meta,
      message:
        "# #{marker} comment found. Fix the issue immediately instead of marking it (NO MERCY doctrine).",
      trigger: "# #{marker}",
      line_no: line_no
    )
  end
end
