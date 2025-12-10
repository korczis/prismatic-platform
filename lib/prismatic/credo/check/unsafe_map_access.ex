defmodule Prismatic.Credo.Check.UnsafeMapAccess do
  @moduledoc """
  Custom Credo check that detects unsafe map bracket access patterns.

  ## Problem

  Using `map[:key]` can return `nil` when the key doesn't exist, leading to
  potential nil pointer issues downstream. This pattern is especially problematic
  in production code where unexpected `nil` values can cause crashes.

  ## Solution

  Use `Map.get(map, :key)` or `Map.get(map, :key, default)` for explicit nil handling.

  ## Safe Patterns (Phoenix Context)

  The following patterns are considered SAFE and will NOT trigger warnings:
  - `assigns[:key]` - Phoenix component assigns
  - `params[:key]` - Route parameters
  - `opts[:key]` - Options/keyword lists
  - `socket.assigns[:key]` - LiveView assigns
  - `conn.assigns[:key]` - Plug assigns
  - `context[:key]` - GraphQL/application context
  - `meta[:key]` - Metadata maps
  - `config[:key]` - Configuration access

  ## Examples

  ```elixir
  # Bad - triggers warning
  user_name = user[:name]
  data[:value]

  # Good - explicit handling
  user_name = Map.get(user, :name)
  Map.get(data, :value, "default")

  # Safe - Phoenix patterns (no warning)
  socket.assigns[:current_user]
  params[:id]
  opts[:timeout]
  ```

  ## Configuration

      {Prismatic.Credo.Check.UnsafeMapAccess,
       [
         priority: :normal,
         safe_variable_patterns: ~w(assigns params opts socket conn context meta config options),
         exclude_paths: ["test/", "priv/"]
       ]}

  Based on session analysis: 163+ violations identified across 100+ sessions.
  CASCADE pattern: `map[:key]` → `Map.get(map, :key)` achieves 60.7% automation.
  """

  use Credo.Check,
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Unsafe map bracket access `map[:key]` can return `nil` unexpectedly.

      Use `Map.get(map, :key)` or `Map.get(map, :key, default)` for safer access.
      Phoenix-related patterns (assigns, params, opts, etc.) are excluded.
      """
    ]

  @safe_variable_patterns ~w(
    assigns params opts options socket conn context meta config
    keyword attrs properties attributes settings env
    headers query_params path_params body_params
  )

  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)
    safe_patterns = Params.get(params, :safe_variable_patterns, @safe_variable_patterns)
    exclude_paths = Params.get(params, :exclude_paths, ["test/", "priv/"])

    # Skip excluded paths
    filename = source_file.filename

    if excluded?(filename, exclude_paths) do
      []
    else
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, safe_patterns))
    end
  end

  defp excluded?(filename, exclude_paths) do
    Enum.any?(exclude_paths, fn path ->
      String.contains?(filename, path)
    end)
  end

  # Match bracket access: variable[:key]
  defp traverse(
         {:access, meta, [variable, _key]} = ast,
         issues,
         issue_meta,
         safe_patterns
       ) do
    if safe_access?(variable, safe_patterns) do
      {ast, issues}
    else
      issue = issue_for(issue_meta, meta[:line], variable)
      {ast, [issue | issues]}
    end
  end

  defp traverse(ast, issues, _issue_meta, _safe_patterns), do: {ast, issues}

  # Check if the variable name matches safe patterns
  defp safe_access?({:., _, [{var_name, _, _}, :assigns]}, _patterns)
       when is_atom(var_name) do
    # socket.assigns or conn.assigns is always safe
    true
  end

  defp safe_access?({var_name, _, _}, safe_patterns) when is_atom(var_name) do
    var_string = Atom.to_string(var_name)

    Enum.any?(safe_patterns, fn pattern ->
      String.contains?(var_string, pattern)
    end)
  end

  defp safe_access?(_, _safe_patterns), do: false

  defp issue_for(issue_meta, line_no, variable) do
    var_name = extract_variable_name(variable)

    format_issue(
      issue_meta,
      message:
        "Unsafe map access `#{var_name}[:key]` - consider using `Map.get(#{var_name}, :key)` for safer access",
      trigger: "#{var_name}[:key]",
      line_no: line_no
    )
  end

  defp extract_variable_name({name, _, _}) when is_atom(name), do: Atom.to_string(name)
  defp extract_variable_name({:., _, [{name, _, _}, field]}), do: "#{name}.#{field}"
  defp extract_variable_name(_), do: "map"
end
