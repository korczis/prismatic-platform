defmodule Prismatic.Credo.Check.Quality.MissingSpec do
  @moduledoc """
  Checks for public functions missing @spec annotations.

  Public functions (def) should have @spec annotations for:
  - Type safety and documentation
  - Better IDE support
  - Dialyzer analysis

  ## Key Distinction

  This check understands the difference between:
  - **@spec** - For regular module functions
  - **@callback** - For behavior definitions

  Behavior modules using @callback are NOT flagged as missing @spec.

  ## Configuration

  To configure this check, add to your `.credo.exs`:

      {Prismatic.Credo.Check.Quality.MissingSpec, [
        # Minimum number of public functions before triggering
        min_functions: 3,
        # Exclude specific files or patterns
        exclude: ["test/support/"]
      ]}

  ## Origin

  Created by AIAD Auto-Evolution based on session learnings:
  - LLM client implementations had 0% @spec coverage
  - Storage traits correctly use @callback (not @spec)

  This check helps prevent such gaps proactively.
  """

  use Credo.Check,
    id: "EX5001",
    category: :design,
    base_priority: :normal,
    explanations: [
      check: """
      Public functions should have @spec annotations for type safety.

      Example:
          @spec my_function(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
          def my_function(name, opts \\\\ []) do
            # implementation
          end

      Note: Behavior modules use @callback instead of @spec.
      """
    ]

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)
    min_functions = Keyword.get(params, :min_functions, 3)

    # Check if this is a behavior module (uses @callback)
    is_behavior_module = behavior_module?(source_file)

    if is_behavior_module do
      # Behavior modules use @callback, not @spec - skip
      []
    else
      # Regular module - check for missing @spec
      check_missing_specs(source_file, issue_meta, min_functions)
    end
  end

  @spec behavior_module?(SourceFile.t()) :: boolean()
  defp behavior_module?(source_file) do
    source_file
    |> SourceFile.source()
    |> String.contains?("@callback")
  end

  @spec check_missing_specs(SourceFile.t(), IssueMeta.t(), non_neg_integer()) :: [Issue.t()]
  defp check_missing_specs(source_file, issue_meta, min_functions) do
    source = SourceFile.source(source_file)

    # Count public functions
    public_functions = count_public_functions(source)

    # If fewer than min_functions, skip
    if public_functions < min_functions do
      []
    else
      # Count @spec annotations
      spec_count = count_specs(source)

      # Check coverage
      coverage = if public_functions > 0, do: spec_count / public_functions * 100, else: 100

      if coverage < 50 do
        # Low coverage - create issue
        [
          format_issue(
            issue_meta,
            message:
              "Low @spec coverage: #{Float.round(coverage, 1)}% (#{spec_count}/#{public_functions} functions)",
            trigger: "@spec",
            line_no: 1
          )
        ]
      else
        []
      end
    end
  end

  @spec count_public_functions(String.t()) :: non_neg_integer()
  defp count_public_functions(source) do
    ~r/^\s*def\s+\w+/m
    |> Regex.scan(source)
    |> length()
  end

  @spec count_specs(String.t()) :: non_neg_integer()
  defp count_specs(source) do
    ~r/@spec\s+\w+/
    |> Regex.scan(source)
    |> length()
  end
end
