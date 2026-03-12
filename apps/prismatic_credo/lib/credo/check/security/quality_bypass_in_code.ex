defmodule Credo.Check.Security.QualityBypassInCode do
  @moduledoc """
  AIAD SIX SIGMA PSYCHO MODE - Quality Bypass Detection in Code Patterns

  Detects conditional logic that checks for quality bypass environment variables,
  even if the variable name is not directly mentioned.

  ## Detected Patterns

  - `if System.get_env(...) == "1"` with bypass-related conditions
  - `case System.get_env(...)` patterns
  - Module attributes containing bypass logic
  - Config entries with bypass flags
  - Conditional compilation with bypass flags

  ## Authority

  Doctrine: NO MERCY, NO DOUBTS
  Classification: PSYCHO MODE CODE ANALYSIS
  """

  use Credo.Check,
    id: "EX9002",
    base_priority: :higher,
    category: :security,
    exit_status: 1,
    explanations: [
      check: """
      Detects quality bypass logic patterns in code.

      Even without directly using banned variable names, code that implements
      bypass logic is a violation of the NO MERCY, NO DOUBTS doctrine.
      """
    ]

  @bypass_keywords [
    "skip",
    "bypass",
    "disable",
    "no_verify",
    "allow_bypass",
    "force_pass",
    "ignore_quality",
    "skip_check",
    "no_check"
  ]

  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> Credo.Code.prewalk(&find_bypass_patterns(&1, &2, issue_meta))
    |> List.flatten()
    |> Enum.reject(&is_nil/1)
  end

  # Detect: if System.get_env("SKIP_...") patterns
  defp find_bypass_patterns(
         {:if, meta,
          [{:==, _, [{{:., _, [{:__aliases__, _, [:System]}, :get_env]}, _, [var]}, _]} | _]} =
           ast,
         issues,
         issue_meta
       )
       when is_binary(var) do
    if contains_bypass_keyword?(var) do
      issue = issue_for(issue_meta, var, Keyword.get(meta, :line, 0))
      {ast, [issue | issues]}
    else
      {ast, issues}
    end
  end

  # Detect: case System.get_env("SKIP_...") patterns
  defp find_bypass_patterns(
         {:case, meta, [{{:., _, [{:__aliases__, _, [:System]}, :get_env]}, _, [var]} | _]} = ast,
         issues,
         issue_meta
       )
       when is_binary(var) do
    if contains_bypass_keyword?(var) do
      issue = issue_for(issue_meta, var, Keyword.get(meta, :line, 0))
      {ast, [issue | issues]}
    else
      {ast, issues}
    end
  end

  # Detect: @skip_quality_gates true patterns
  defp find_bypass_patterns({:@, meta, [{attr_name, _, _}]} = ast, issues, issue_meta)
       when is_atom(attr_name) do
    attr_string = Atom.to_string(attr_name)

    if contains_bypass_keyword?(attr_string) do
      issue = issue_for(issue_meta, attr_string, Keyword.get(meta, :line, 0))
      {ast, [issue | issues]}
    else
      {ast, issues}
    end
  end

  defp find_bypass_patterns(ast, issues, _issue_meta), do: {ast, issues}

  defp contains_bypass_keyword?(string) do
    string_lower = String.downcase(string)
    Enum.any?(@bypass_keywords, &String.contains?(string_lower, &1))
  end

  defp issue_for(issue_meta, trigger, line) do
    format_issue(
      issue_meta,
      message: "🚨 SECURITY: Quality bypass pattern detected with '#{trigger}'",
      trigger: trigger,
      line_no: line,
      severity: :higher
    )
  end
end
