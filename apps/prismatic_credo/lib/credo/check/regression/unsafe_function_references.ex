defmodule Credo.Check.Regression.UnsafeFunctionReferences do
  @moduledoc """
  Detects direct calls to functions that might not exist at compile time, requiring safe wrappers.

  ## Rationale

  During release infrastructure development, we encountered compilation warnings for
  undefined function calls like `Prismatic.Release.current_version/0` that may not
  exist in all environments. These require safe wrappers using `apply/3` pattern.

  ## Problem Pattern

  Direct function calls to modules that might not exist cause compilation warnings:

      def get_version do
        Prismatic.Release.current_version()  # Warning if module doesn't exist
      end

  ## Safe Alternatives

      # Bad - Direct call to potentially missing function
      def get_version do
        Prismatic.Release.current_version()
      end

      # Good - Safe wrapper pattern
      defp safe_current_version do
        if Code.ensure_loaded?(Prismatic.Release) and
           function_exported?(Prismatic.Release, :current_version, 0) do
          apply(Prismatic.Release, :current_version, [])
        else
          "0.1.0"  # Fallback
        end
      end

      # Good - Application version fallback
      defp safe_current_version do
        case :application.get_key(:prismatic, :vsn) do
          {:ok, version} -> to_string(version)
          :undefined -> "0.1.0"
        end
      end

  ## Detected Patterns

  - Calls to `*.Release.*` functions
  - Calls to optional MCP modules
  - Calls to feature-gated modules (behind compile flags)

  ## Authority

  Based on session insights from 2026-02-22 release dashboard safe wrapper implementation.
  Prevents compilation warnings for missing optional dependencies.

  ## Configuration

      {Credo.Check.Regression.UnsafeFunctionReferences, [
        risky_modules: ["Release", "MCP", "Features"]
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_paths: ["test/", "config/", "garden/", "deps/", "_build/"],
    risky_modules: ["Release", "MCP", "Feature", "Optional"]
  ]

  use Credo.Check,
    base_priority: :normal,
    category: :warning,
    tags: [:regression, :prismatic, :safety, :optional_deps]

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)
    risky_modules = Params.get(params, :risky_modules, @default_params)

    if should_check?(source_file.filename, exclude_paths) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, risky_modules))
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths) do
    # Only check LiveView and library files
    is_relevant_file =
      String.ends_with?(filename, [".ex", ".exs"]) and
        (String.contains?(filename, "/lib/") or
           String.contains?(filename, "_live.ex"))

    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))
    is_credo_file = String.contains?(filename, "prismatic_credo/")

    is_relevant_file and not is_excluded and not is_credo_file
  end

  # Match module function calls: Module.function(args)
  defp traverse(
         {{:., _meta1, [{:__aliases__, _meta2, module_parts}, function_name]}, meta3, args} = ast,
         issues,
         issue_meta,
         risky_modules
       ) do
    module_name = Module.concat(module_parts)
    full_module = inspect(module_name)

    if is_risky_module?(full_module, risky_modules) and not in_safe_wrapper?(ast) do
      {ast,
       [
         issue_for(
           issue_meta,
           Keyword.get(meta3, :line),
           full_module,
           function_name,
           length(args)
         )
         | issues
       ]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _risky_modules) do
    {ast, issues}
  end

  defp is_risky_module?(full_module, risky_modules) do
    Enum.any?(risky_modules, fn risky ->
      String.contains?(full_module, risky)
    end)
  end

  # Check if we're already inside a safe wrapper pattern
  defp in_safe_wrapper?(_ast) do
    # This is a simplified check - in practice, we'd need to walk up the AST
    # to see if we're inside an apply/3, Code.ensure_loaded?/1, or function_exported?/3
    false
  end

  defp issue_for(issue_meta, line_no, module_name, function_name, arity) do
    suggestion = get_suggestion(module_name)

    message =
      "Direct call to potentially missing function #{module_name}.#{function_name}/#{arity}. " <>
        suggestion

    format_issue(
      issue_meta,
      message: message,
      trigger: "#{module_name}.#{function_name}",
      line_no: line_no
    )
  end

  defp get_suggestion(module_name) do
    cond do
      String.contains?(module_name, "Release") ->
        "Use safe wrapper with :application.get_key/2 fallback or Code.ensure_loaded?/1 + apply/3."

      String.contains?(module_name, "MCP") ->
        "Use Code.ensure_loaded?/1 check before calling MCP functions."

      String.contains?(module_name, "Feature") ->
        "Check feature flags before calling feature-gated functions."

      true ->
        "Use Code.ensure_loaded?/1 + function_exported?/3 + apply/3 pattern for optional modules."
    end
  end
end
