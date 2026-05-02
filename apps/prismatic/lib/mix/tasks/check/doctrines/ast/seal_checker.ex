# SEAL:EXEMPT - AST pattern detector intentionally references banned patterns as detector reference.
defmodule Mix.Tasks.Check.Doctrines.Ast.SealChecker do
  @moduledoc """
  SEAL doctrine AST pattern detection (v3.0 — STEROIDS).

  Deep AST-aware security analysis complementing the regex-based scanner.
  Catches patterns that regex cannot reliably detect by walking the Elixir AST.

  ## Checks

  1. **SQL injection** — `fragment("...#\{var}...")` with interpolation segments
  2. **Code evaluation** — `Code.eval_*` with non-literal (dynamic) arguments
  3. **Hardcoded secrets** — Variable assignments matching known secret prefixes
  4. **Unsafe deserialization** — `:erlang.binary_to_term/1` without `[:safe]` option
  5. **Path traversal** — `File.*` calls with interpolated path arguments
  6. **Timing attack** — `==` comparison where one side is a secret/token variable
  7. **IO.inspect in lib/** — Debug output left in production code
  """

  @secret_patterns ~w(sk- ghp_ gho_ AKIA xox AWS_SECRET eyJ Bearer\ )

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
      check_hardcoded_secrets(node, context),
      check_unsafe_deserialization(node, context),
      check_path_traversal(node, context),
      check_timing_attack(node, context),
      check_io_inspect(node, context)
    ])
  end

  # --- CHECK 1: fragment("...#{var}...") - SQL injection ---

  @spec check_sql_injection(Macro.t(), map()) :: [map()]
  defp check_sql_injection(
         {:fragment, meta, [{:<<>>, _, segments} | _]},
         context
       ) do
    if has_interpolation?(segments) do
      [
        violation(
          context,
          meta,
          :sql_injection,
          "SQL injection: string interpolation in fragment(). Use parameterized query: fragment(\"col = ?\", ^value)."
        )
      ]
    else
      []
    end
  end

  defp check_sql_injection(_, _), do: []

  # --- CHECK 2: Code.eval_* with non-literal argument ---

  @eval_functions [:eval_string, :eval_quoted, :eval_file]

  @spec check_code_evaluation(Macro.t(), map()) :: [map()]
  defp check_code_evaluation(
         {{:., meta, [{:__aliases__, _, [:Code]}, fn_name]}, _call_meta, [arg | _]},
         context
       )
       when fn_name in @eval_functions do
    unless is_binary(arg) do
      [
        violation(
          context,
          meta,
          :code_execution,
          "Code.#{fn_name} with dynamic input. Use allowlisted operations instead."
        )
      ]
    else
      []
    end
  end

  defp check_code_evaluation(_, _), do: []

  # --- CHECK 3: Hardcoded secrets in variable assignments ---

  @spec check_hardcoded_secrets(Macro.t(), map()) :: [map()]
  defp check_hardcoded_secrets({:=, meta, [{name, _, _}, value]}, context)
       when is_atom(name) and is_binary(value) do
    name_str = Atom.to_string(name)

    if secret_variable_name?(name_str) and matches_secret_pattern?(value) do
      [
        violation(
          context,
          meta,
          :hardcoded_secret,
          "Hardcoded secret in '#{name}'. Use System.get_env/1 or application config."
        )
      ]
    else
      []
    end
  end

  defp check_hardcoded_secrets(_, _), do: []

  # --- CHECK 4: :erlang.binary_to_term without [:safe] ---

  @spec check_unsafe_deserialization(Macro.t(), map()) :: [map()]
  defp check_unsafe_deserialization(
         {{:., meta, [:erlang, :binary_to_term]}, _call_meta, args},
         context
       ) do
    has_safe_opt =
      case args do
        [_data, opts] when is_list(opts) -> :safe in opts
        _ -> false
      end

    unless has_safe_opt do
      [
        violation(
          context,
          meta,
          :unsafe_deserialization,
          ":erlang.binary_to_term/1 without [:safe]. Allows arbitrary atom/function creation. Use binary_to_term(data, [:safe])."
        )
      ]
    else
      []
    end
  end

  defp check_unsafe_deserialization(_, _), do: []

  # --- CHECK 5: File.* with interpolated paths ---

  @file_ops [:read, :read!, :write, :write!, :stream!, :rm, :rm!, :cp, :cp!, :mkdir, :mkdir_p]

  @spec check_path_traversal(Macro.t(), map()) :: [map()]
  defp check_path_traversal(
         {{:., meta, [{:__aliases__, _, [:File]}, fn_name]}, _call_meta,
          [{:<<>>, _, segments} | _]},
         context
       )
       when fn_name in @file_ops do
    if has_interpolation?(segments) do
      [
        violation(
          context,
          meta,
          :path_traversal,
          "File.#{fn_name} with interpolated path. Validate and sandbox path to prevent directory traversal."
        )
      ]
    else
      []
    end
  end

  defp check_path_traversal(_, _), do: []

  # --- CHECK 6: Timing attack — == comparison with secret variable ---

  @secret_var_names ~w(token secret password api_key webhook_secret admin_token
                       auth_token access_token refresh_token signing_key private_key)a

  @spec check_timing_attack(Macro.t(), map()) :: [map()]
  defp check_timing_attack({:==, meta, [left, right]}, context) do
    left_is_secret = secret_operand?(left)
    right_is_secret = secret_operand?(right)

    if left_is_secret or right_is_secret do
      [
        violation(
          context,
          meta,
          :timing_attack,
          "Secret compared with == (vulnerable to timing attack). Use Plug.Crypto.secure_compare/2."
        )
      ]
    else
      []
    end
  end

  defp check_timing_attack(_, _), do: []

  @spec secret_operand?(Macro.t()) :: boolean()
  defp secret_operand?({name, _, _}) when is_atom(name) do
    name in @secret_var_names or
      Atom.to_string(name) |> String.contains?("secret") or
      Atom.to_string(name) |> String.contains?("_token")
  end

  defp secret_operand?({{:., _, [{_, _, _}, field]}, _, _}) when is_atom(field) do
    field in @secret_var_names or
      Atom.to_string(field) |> String.contains?("secret") or
      Atom.to_string(field) |> String.contains?("_token")
  end

  defp secret_operand?(_), do: false

  # --- CHECK 7: IO.inspect/dbg in production code ---

  @spec check_io_inspect(Macro.t(), map()) :: [map()]
  defp check_io_inspect({{:., meta, [{:__aliases__, _, [:IO]}, :inspect]}, _, _}, context) do
    [
      violation(
        context,
        meta,
        :io_inspect_prod,
        "IO.inspect in production code. Remove debug output before committing."
      )
    ]
  end

  defp check_io_inspect({:dbg, meta, _}, context) do
    [
      violation(
        context,
        meta,
        :io_inspect_prod,
        "dbg() in production code. Remove debug macro before committing."
      )
    ]
  end

  defp check_io_inspect(_, _), do: []

  # --- Helpers ---

  @spec violation(map(), keyword(), atom(), String.t()) :: map()
  defp violation(context, meta, violation_type, message) do
    %{
      file: context.file,
      line: Keyword.get(meta, :line, 0),
      column: Keyword.get(meta, :column, nil),
      doctrine: :seal,
      violation_type: violation_type,
      message: message,
      pillar: :seal
    }
  end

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
      String.contains?(name, "api_key") or
      String.contains?(name, "private_key") or
      String.contains?(name, "signing_key")
  end

  @spec matches_secret_pattern?(String.t()) :: boolean()
  defp matches_secret_pattern?(value) do
    String.length(value) > 8 and
      Enum.any?(@secret_patterns, &String.starts_with?(value, &1))
  end
end
