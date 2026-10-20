# PERF:EXEMPT - AST pattern detector intentionally references banned patterns as detector reference.
defmodule Mix.Tasks.Check.Doctrines.Ast.PerfChecker do
  @moduledoc """
  PERF doctrine AST pattern detection.

  Detects performance anti-patterns using AST analysis:
  - length(list) == 0 or length(list) > 0 (O(n) instead of O(1))
  - Repo.all without limit (unbounded queries)
  - N+1 queries (Repo calls inside Enum.map/each)
  """

  @doc """
  Check a single AST node for PERF doctrine violations.

  ## Examples

      iex> ast = quote do: length([1, 2]) == 0
      iex> violations = Mix.Tasks.Check.Doctrines.Ast.PerfChecker.check_node(ast, %{file: "test.ex"})
      iex> Enum.map(violations, & &1.violation_type)
      [:length_comparison]
  """
  @spec check_node(Macro.t(), map()) :: [map()]
  def check_node(node, context) do
    List.flatten([
      check_length_comparison(node, context),
      check_unbounded_repo_all(node, context),
      check_n_plus_one(node, context)
    ])
  end

  # length(x) == 0 or length(x) > 0
  @spec check_length_comparison(Macro.t(), map()) :: [map()]
  defp check_length_comparison({op, meta, [{:length, _, [_]}, 0]}, context)
       when op in [:==, :>] do
    suggestion = if op == :==, do: "list == []", else: "list != []"

    [
      %{
        file: context.file,
        line: Keyword.get(meta, :line, 0),
        column: Keyword.get(meta, :column, nil),
        doctrine: :perf,
        violation_type: :length_comparison,
        message: "length/1 is O(n) for emptiness check. Use #{suggestion} or Enum.empty?/1.",
        pillar: :perf
      }
    ]
  end

  defp check_length_comparison(_, _), do: []

  # Repo.all without limit in pipeline
  @spec check_unbounded_repo_all(Macro.t(), map()) :: [map()]
  defp check_unbounded_repo_all(
         {{:., meta, [{:__aliases__, _, repo_parts}, :all]}, _call_meta, [query_arg | _]},
         context
       ) do
    repo_name = List.last(repo_parts)

    if repo_name == :Repo and not has_limit_in_pipeline?(query_arg) do
      [
        %{
          file: context.file,
          line: Keyword.get(meta, :line, 0),
          column: Keyword.get(meta, :column, nil),
          doctrine: :perf,
          violation_type: :unbounded_repo_all,
          message: "Repo.all/1 without limit. Add |> limit(N) to prevent unbounded results.",
          pillar: :perf
        }
      ]
    else
      []
    end
  end

  defp check_unbounded_repo_all(_, _), do: []

  # Enum.map/each with Repo call inside fn body
  @spec check_n_plus_one(Macro.t(), map()) :: [map()]
  defp check_n_plus_one(
         {{:., meta, [{:__aliases__, _, [:Enum]}, enum_fn]}, _call_meta,
          [_list, {:fn, _, [{:->, _, [_params, body]}]}]},
         context
       )
       when enum_fn in [:map, :each, :flat_map, :filter] do
    if contains_repo_call?(body) do
      [
        %{
          file: context.file,
          line: Keyword.get(meta, :line, 0),
          column: Keyword.get(meta, :column, nil),
          doctrine: :perf,
          violation_type: :n_plus_one,
          message:
            "N+1 query: Repo call inside Enum.#{enum_fn}/2. Use a single query with `where: field in ^ids`.",
          pillar: :perf
        }
      ]
    else
      []
    end
  end

  defp check_n_plus_one(_, _), do: []

  # Check if query pipeline contains limit
  @spec has_limit_in_pipeline?(Macro.t()) :: boolean()
  defp has_limit_in_pipeline?(ast) do
    {_, found} =
      Macro.prewalk(ast, false, fn
        {:limit, _, _} = node, _acc -> {node, true}
        node, acc -> {node, acc}
      end)

    found
  end

  # Check if AST contains Repo.get/one/all call.
  #
  # A same-named call on another module (`Map.get/2`) keeps the accumulator as it
  # is. It used to reset it to false, so a Repo call followed by any `Map.get`
  # in the same body was forgotten and a real N+1 reported clean.
  @spec contains_repo_call?(Macro.t()) :: boolean()
  defp contains_repo_call?(ast) do
    {_, found} =
      Macro.prewalk(ast, false, fn
        {{:., _, [{:__aliases__, _, repo_parts}, fn_name]}, _, _} = node, acc
        when fn_name in [:get, :get!, :one, :one!, :all] ->
          if List.last(repo_parts) == :Repo, do: {node, true}, else: {node, acc}

        node, acc ->
          {node, acc}
      end)

    found
  end
end
