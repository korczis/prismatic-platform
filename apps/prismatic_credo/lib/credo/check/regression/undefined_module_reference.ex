defmodule Credo.Check.Regression.UndefinedModuleReference do
  @moduledoc """
  Detects references to undefined modules that cause compilation warnings.

  ## Rationale

  Undefined module references cause compilation warnings and runtime errors.

  ## Historical Context

  - 2025-11-24: ALPHA SQUAD Batch 2 - Fixed AIAD.JSON → Jason (8 files, 39 warnings)
  - Pattern: AIAD.JSON.encode/decode → Jason.encode/decode

  ## Known Problematic Patterns

  - AIAD.JSON (should be Jason)
  - Incorrect module aliases

  ## Example

      # Bad
      def encode_data(data) do
        AIAD.JSON.encode(data)  # ❌ AIAD.JSON doesn't exist
      end

      # Good
      alias Jason, as: JSON

      def encode_data(data) do
        JSON.encode(data)  # ✅ or Jason.encode(data)
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    known_undefined: ["AIAD.JSON"]
  ]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    known_undefined = Params.get(params, :known_undefined, @default_params)

    Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, known_undefined))
  end

  defp traverse({:__aliases__, meta, module_parts} = ast, issues, issue_meta, known_undefined) do
    # Filter out AST nodes, only convert actual atoms
    module_name =
      module_parts
      |> Enum.filter(&is_atom/1)
      |> Enum.map_join(".", &Atom.to_string/1)

    line_no = Keyword.get(meta, :line)

    if module_name != "" and module_name in known_undefined do
      {ast, [issue_for(issue_meta, line_no, module_name) | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _known_undefined) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no, module_name) do
    suggestion =
      case module_name do
        "AIAD.JSON" -> "Use Jason instead"
        _ -> "Verify module exists"
      end

    format_issue(
      issue_meta,
      message: "Reference to undefined module #{module_name}. #{suggestion}",
      trigger: module_name,
      line_no: line_no
    )
  end
end
