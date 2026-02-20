defmodule Credo.Check.Regression.ForbiddenStubRaise do
  @moduledoc """
  Detects `raise "not implemented"` and `raise :not_implemented` in production code.

  ## Rationale

  The NO MERCY, NO DOUBTS doctrine requires all code to be production-ready from
  the moment of creation. Stub raises indicate incomplete implementations that
  must be fully implemented before committing.

  ## Safe Alternatives

  - Implement the function fully with proper logic
  - Use behaviour callbacks with `@optional_callbacks` for optional functions
  - Return `{:error, :not_supported}` tuple for genuinely unsupported operations

  ## Example

      # Bad - stub raise in production code
      defmodule MyModule do
        def process(data) do
          raise "not implemented"  # Incomplete implementation
        end
      end

      # Good - fully implemented
      defmodule MyModule do
        def process(data) do
          data
          |> validate()
          |> transform()
          |> persist()
        end
      end

  ## Configuration

      {Credo.Check.Regression.ForbiddenStubRaise, []}
  """

  @explanation [check: @moduledoc]
  @default_params [
    exclude_paths: ["test/", "config/", "garden/"]
  ]

  use Credo.Check, category: :warning, base_priority: :high

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    if should_check?(source_file.filename, exclude_paths) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, exclude_paths) do
    is_lib_file = String.contains?(filename, "/lib/") or String.starts_with?(filename, "lib/")
    is_excluded = Enum.any?(exclude_paths, &String.contains?(filename, &1))

    # Also exclude quality tooling that references these patterns
    is_quality_tool =
      String.contains?(filename, "mix/tasks/quality/") or
        String.contains?(filename, "prismatic_credo/")

    is_lib_file and not is_excluded and not is_quality_tool
  end

  # raise "not implemented"
  defp traverse({:raise, meta, [message]} = ast, issues, issue_meta)
       when is_binary(message) do
    normalized = String.downcase(message)

    if String.contains?(normalized, "not implemented") do
      {ast,
       [issue_for(issue_meta, Keyword.get(meta, :line), "raise \"not implemented\"") | issues]}
    else
      {ast, issues}
    end
  end

  # raise :not_implemented
  defp traverse({:raise, meta, [:not_implemented]} = ast, issues, issue_meta) do
    {ast,
     [issue_for(issue_meta, Keyword.get(meta, :line), "raise :not_implemented") | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no, trigger) do
    format_issue(
      issue_meta,
      message:
        "#{trigger} found in production code. Implement the function fully (NO MERCY doctrine).",
      trigger: trigger,
      line_no: line_no
    )
  end
end
