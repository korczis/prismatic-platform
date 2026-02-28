defmodule Credo.Check.Regression.StringToAtomMemoryLeak do
  @moduledoc """
  Detects unsafe String.to_atom/1 usage that can cause memory leaks.

  ## Rationale

  Atoms are never garbage collected. String.to_atom/1 with dynamic input
  creates unbounded atoms leading to memory exhaustion.

  ## Historical Context

  - 2025-11-22: Fixed mendelized_consciousness.ex unbounded atom creation
  - 2025-11-22: Fixed mcp/resources.ex dynamic atom map
  - Total: 413 String.to_atom occurrences scanned

  ## Safe Alternatives

  - `String.to_existing_atom/1` with explicit whitelist
  - Pre-generate atom lists at compile time
  - Use maps with string keys instead of atoms

  ## Example

      # Bad
      def process_event(event_name) do
        String.to_atom(event_name)  # ❌ Unbounded atoms
      end

      # Good
      @valid_events ~w(user_created user_updated user_deleted)a

      def process_event(event_name) when event_name in @valid_events do
        event_name  # ✅ Bounded atom whitelist
      end

      # Also Good
      def process_event(event_name) do
        String.to_existing_atom(event_name)  # ✅ Only existing atoms
      rescue
        ArgumentError -> {:error, :invalid_event}
      end
  """

  @explanation [check: @moduledoc]
  @default_params [
    whitelist_files: ~w(config/ test/support/ priv/repo/migrations/)
  ]

  use Credo.Check, category: :warning, base_priority: :high

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    whitelist = Params.get(params, :whitelist_files, @default_params)

    if should_check?(source_file.filename, whitelist) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta))
    else
      []
    end
  end

  defp should_check?(filename, whitelist) do
    not Enum.any?(whitelist, &String.starts_with?(filename, &1))
  end

  defp traverse({:., _, [{:__aliases__, meta, [:String]}, :to_atom]} = ast, issues, issue_meta) do
    {ast, [issue_for(issue_meta, Keyword.get(meta, :line)) | issues]}
  end

  defp traverse(ast, issues, _issue_meta) do
    {ast, issues}
  end

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message:
        "String.to_atom/1 creates unbounded atoms. Use String.to_existing_atom/1 with whitelist.",
      trigger: "String.to_atom",
      line_no: line_no
    )
  end
end
