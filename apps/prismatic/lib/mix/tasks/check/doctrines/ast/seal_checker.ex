defmodule Mix.Tasks.Check.Doctrines.Ast.SealChecker do
  @moduledoc """
  SEAL doctrine AST pattern detection.

  Detects security anti-patterns using AST analysis:
  - SQL injection via string interpolation in Ecto fragments
  - Code.eval_string with non-literal arguments
  - Hardcoded secrets matching known patterns
  """

  @secret_patterns ~w(sk- ghp_ gho_ AKIA xox AWS_SECRET)

  @doc """
  Check a single AST node for SEAL doctrine violations.

  ## Examples

      iex> ast = quote do: api_key = "not_a_secret"
      iex> violations = Mix.Tasks.Check.Doctrines.Ast.SealChecker.check_node(ast, %{file: "test.ex"})
      iex> is_list(violations)
      true
  """
  @spec check_node(Macro.t(), map()) :: [map()]
  def check_node(node, context) do
    List.flatten([
      check_sql_injection(node, context),
      check_code_evaluation(node, context),
      check_hardcoded_secrets(node, context)
    ])
  end

  # fragment("...#{var}...") - SQL injection
  @spec check_sql_injection(Macro.t(), map()) :: [map()]
  defp check_sql_injection(
         {:fragment, meta, [{:<<>>, _, segments} | _]},
         context
       ) do
    if has_interpolation?(segments) do
      [
        %{
          file: context.file,
          line: Keyword.get(meta, :line, 0),
          column: Keyword.get(meta, :column, nil),
          doctrine: :seal,
          violation_type: :sql_injection,
          message:
            "SQL injection: string interpolation in fragment(). Use parameterized query: fragment(\"col = ?\", ^value).",
          pillar: :seal
        }
      ]
    else
      []
    end
  end

  defp check_sql_injection(_, _), do: []

  # Code evaluation functions with non-literal argument
  # This detects dangerous dynamic code execution patterns
  @eval_functions [:eval_string, :eval_quoted, :eval_file]

  @spec check_code_evaluation(Macro.t(), map()) :: [map()]
  defp check_code_evaluation(
         {{:., meta, [{:__aliases__, _, [:Code]}, fn_name]}, _call_meta, [arg | _]},
         context
       )
       when fn_name in @eval_functions do
    unless is_binary(arg) do
      [
        %{
          file: context.file,
          line: Keyword.get(meta, :line, 0),
          column: Keyword.get(meta, :column, nil),
          doctrine: :seal,
          violation_type: :code_execution,
          message: "Code.#{fn_name} with dynamic input. Use allowlisted operations instead.",
          pillar: :seal
        }
      ]
    else
      []
    end
  end

  defp check_code_evaluation(_, _), do: []

  # Hardcoded secrets in assignments
  @spec check_hardcoded_secrets(Macro.t(), map()) :: [map()]
  defp check_hardcoded_secrets({:=, meta, [{name, _, _}, value]}, context)
       when is_atom(name) and is_binary(value) do
    name_str = Atom.to_string(name)

    if secret_variable_name?(name_str) and matches_secret_pattern?(value) do
      [
        %{
          file: context.file,
          line: Keyword.get(meta, :line, 0),
          column: Keyword.get(meta, :column, nil),
          doctrine: :seal,
          violation_type: :hardcoded_secret,
          message: "Hardcoded secret in '#{name}'. Use System.get_env/1 or application config.",
          pillar: :seal
        }
      ]
    else
      []
    end
  end

  defp check_hardcoded_secrets(_, _), do: []

  @spec has_interpolation?([Macro.t()]) :: boolean()
  defp has_interpolation?(segments) when is_list(segments) do
    Enum.any?(segments, fn
      {:"::", _, _} -> true
      _ -> false
    end)
  end

  defp has_interpolation?(_), do: false

  @spec secret_variable_name?(String.t()) :: boolean()
  defp secret_variable_name?(name) do
    String.contains?(name, "key") or
      String.contains?(name, "secret") or
      String.contains?(name, "token") or
      String.contains?(name, "password") or
      String.contains?(name, "api_key")
  end

  @spec matches_secret_pattern?(String.t()) :: boolean()
  defp matches_secret_pattern?(value) do
    String.length(value) > 8 and
      Enum.any?(@secret_patterns, &String.starts_with?(value, &1))
  end
end
