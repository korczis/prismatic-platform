defmodule Credo.Check.Design.OptimizedModuleNaming do
  @moduledoc """
  Optimized version of ModuleNaming check with performance enhancements.
  """

  use Credo.Check,
    category: :design,
    base_priority: :high,
    exit_status: 2

  use Credo.Check.Performance.OptimizedAstCache

  alias Credo.Check.Params

  @explanation [
    check: """
    Optimized detection of module names with anti-pattern suffixes.
    See original ModuleNaming for full documentation.
    """
  ]

  @default_params [
    forbidden_suffixes: ["Manager", "Handler", "Utils", "Helper"],
    exclude_test_files: false
  ]

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    cached_check(source_file, params, &check_module_naming_optimized/3)
  end

  defp check_module_naming_optimized(source_file, params, issue_meta) do
    if should_check?(source_file, params) do
      violations = fast_traverse(source_file, [:module_naming])

      Enum.map(violations, fn violation ->
        {module_name, suffix} = violation.type

        format_issue(
          issue_meta,
          message:
            "Module name `#{module_name}` ends with `#{suffix}` which is an anti-pattern. Use domain-specific names that express actual behavior.",
          trigger: suffix,
          line_no: violation.line,
          severity: :high
        )
      end)
    else
      []
    end
  end

  defp should_check?(source_file, params) do
    exclude_test_files = Params.get(params, :exclude_test_files, @default_params)
    filename = source_file.filename

    if exclude_test_files do
      not is_test_file?(filename)
    else
      true
    end
  end

  @test_file_pattern ~r/_test\.exs$|\/test\//

  defp is_test_file?(filename), do: Regex.match?(@test_file_pattern, filename)
end
