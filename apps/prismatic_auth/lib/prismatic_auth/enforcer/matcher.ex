defmodule PrismaticAuth.Enforcer.Matcher do
  @moduledoc """
  Boolean expression matcher for authorization policies.

  ## Absorption Origin

  Absorbed from casbin-ex matcher engine. Evaluates boolean expressions
  that combine request attributes with policy rules.

  ## Supported Operations

  - `==`, `!=` - Equality comparison
  - `&&`, `||` - Logical AND/OR
  - `g(sub, role)` - Role grouping check
  - `r.attr` - Request attribute access
  - `p.attr` - Policy attribute access
  - Custom functions via `add_function/2`

  ## Example Expressions

      # Simple equality
      "r.sub == p.sub && r.obj == p.obj && r.act == p.act"

      # With role grouping
      "g(r.sub, p.sub) && r.obj == p.obj && r.act == p.act"

      # With custom function
      "keyMatch(r.obj, p.obj) && r.act == p.act"

  """

  @type request :: [String.t()]
  @type policy :: [String.t()]
  @type groupings :: %{atom() => [[String.t()]]}
  @type functions :: %{atom() => function()}
  @type context :: map()

  @doc """
  Evaluate a matcher expression against policies.

  Returns `true` if any policy matches the request.
  """
  @spec evaluate(String.t(), request(), [policy()], groupings(), functions(), context()) :: boolean()
  @doc """
  Executes evaluate.

iex> PrismaticAuth.Enforcer.Matcher.evaluate(arg_1, arg_1, arg_1, arg_1, fn x -> x end, arg_1)
    result

iex> PrismaticAuth.Enforcer.Matcher.evaluate(arg_2, arg_2, arg_2, arg_2, fn x -> x end, arg_2)
    result

iex> PrismaticAuth.Enforcer.Matcher.evaluate(arg_3, arg_3, arg_3, arg_3, fn x -> x end, arg_3)
    result
  """
  def evaluate(matcher, request, policies, groupings, functions, context) do
    # For each policy, check if the matcher expression is satisfied
    Enum.any?(policies, fn policy ->
      evaluate_single(matcher, request, policy, groupings, functions, context)
    end)
  end

  @doc """
  Evaluate a matcher expression against a single policy.
  """
  @spec evaluate_single(String.t(), request(), policy(), groupings(), functions(), context()) :: boolean()
  @doc """
  Executes evaluate single.

iex> PrismaticAuth.Enforcer.Matcher.evaluate_single(arg_1, arg_1, arg_1, arg_1, fn x -> x end, arg_1)
    result

iex> PrismaticAuth.Enforcer.Matcher.evaluate_single(arg_2, arg_2, arg_2, arg_2, fn x -> x end, arg_2)
    result

iex> PrismaticAuth.Enforcer.Matcher.evaluate_single(arg_3, arg_3, arg_3, arg_3, fn x -> x end, arg_3)
    result
  """
  def evaluate_single(matcher, request, policy, groupings, functions, context) do
    # Build the evaluation context
    bindings = build_bindings(request, policy, groupings, functions, context)

    # Parse and evaluate the expression
    evaluate_expression(matcher, bindings)
  end

  # ============================================================================
  # Expression Evaluation
  # ============================================================================

  defp evaluate_expression(expr, bindings) do
    expr
    |> tokenize()
    |> parse_expression(bindings)
    |> case do
      {:ok, result} -> result
      {:error, _} -> false
    end
  end

  defp tokenize(expr) do
    # Tokenize the expression into parts
    expr
    |> String.replace("&&", " && ")
    |> String.replace("||", " || ")
    |> String.replace("==", " == ")
    |> String.replace("!=", " != ")
    |> String.replace("(", " ( ")
    |> String.replace(")", " ) ")
    |> String.replace(",", " , ")
    |> String.split()
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_expression(tokens, bindings) do
    try do
      result = parse_or(tokens, bindings)
      {:ok, result}
    rescue
      e -> {:error, e}
    end
  end

  defp parse_or(tokens, bindings) do
    {left, rest} = parse_and(tokens, bindings)

    case rest do
      ["||" | rest2] ->
        {right, rest3} = parse_and(rest2, bindings)
        do_or(left, right, rest3, bindings)

      _ ->
        left
    end
  end

  defp do_or(left, right, rest, bindings) do
    result = left or right

    case rest do
      ["||" | rest2] ->
        {next_right, rest3} = parse_and(rest2, bindings)
        do_or(result, next_right, rest3, bindings)

      _ ->
        result
    end
  end

  defp parse_and(tokens, bindings) do
    {left, rest} = parse_comparison(tokens, bindings)

    case rest do
      ["&&" | rest2] ->
        {right, rest3} = parse_comparison(rest2, bindings)
        {do_and(left, right, rest3, bindings), []}

      _ ->
        {left, rest}
    end
  end

  defp do_and(left, right, rest, bindings) do
    result = left and right

    case rest do
      ["&&" | rest2] ->
        {next_right, rest3} = parse_comparison(rest2, bindings)
        do_and(result, next_right, rest3, bindings)

      _ ->
        result
    end
  end

  defp parse_comparison(tokens, bindings) do
    {left, rest} = parse_term(tokens, bindings)

    case rest do
      ["==" | rest2] ->
        {right, rest3} = parse_term(rest2, bindings)
        {left == right, rest3}

      ["!=" | rest2] ->
        {right, rest3} = parse_term(rest2, bindings)
        {left != right, rest3}

      _ ->
        {left, rest}
    end
  end

  defp parse_term(["(" | rest], bindings) do
    result = parse_or(rest, bindings)
    # Skip closing paren - simplified
    {result, skip_until_close_paren(rest)}
  end

  defp parse_term([token | rest], bindings) do
    cond do
      # Function call: g(r.sub, p.sub) or keyMatch(r.obj, p.obj)
      String.contains?(token, "(") ->
        parse_function_call([token | rest], bindings)

      # Variable access: r.sub, p.obj
      String.starts_with?(token, "r.") or String.starts_with?(token, "p.") ->
        {resolve_variable(token, bindings), rest}

      # Boolean literals
      token == "true" ->
        {true, rest}

      token == "false" ->
        {false, rest}

      # String literal (quoted)
      String.starts_with?(token, "\"") ->
        {String.trim(token, "\""), rest}

      # Raw value
      true ->
        {token, rest}
    end
  end

  defp parse_term([], _bindings), do: {false, []}

  defp skip_until_close_paren(tokens) do
    Enum.drop_while(tokens, &(&1 != ")"))
    |> case do
      [")" | rest] -> rest
      _ -> []
    end
  end

  # ============================================================================
  # Function Calls
  # ============================================================================

  defp parse_function_call(tokens, bindings) do
    # Join tokens until we have balanced parens
    {func_tokens, rest} = collect_function_tokens(tokens, 0, [])
    func_str = Enum.join(func_tokens, " ")

    # Parse function name and args
    case Regex.run(~r/^(\w+)\s*\(\s*(.+)\s*\)$/, func_str) do
      [_, func_name, args_str] ->
        args = parse_function_args(args_str, bindings)
        result = call_function(func_name, args, bindings)
        {result, rest}

      _ ->
        {false, rest}
    end
  end

  defp collect_function_tokens([], _depth, acc), do: {Enum.reverse(acc), []}

  defp collect_function_tokens([token | rest], depth, acc) do
    open_count = count_char(token, "(")
    close_count = count_char(token, ")")
    new_depth = depth + open_count - close_count

    if new_depth <= 0 and depth > 0 do
      {Enum.reverse([token | acc]), rest}
    else
      collect_function_tokens(rest, new_depth, [token | acc])
    end
  end

  defp count_char(str, char) do
    str |> String.graphemes() |> Enum.count(&(&1 == char))
  end

  defp parse_function_args(args_str, bindings) do
    args_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&resolve_variable(&1, bindings))
  end

  defp call_function("g", [subject, role], bindings) do
    # Grouping function for RBAC
    groupings = Map.get(bindings, :groupings, %{})
    g_rules = Map.get(groupings, :g, [])

    # Check if subject has the role directly or transitively
    has_role?(subject, role, g_rules, MapSet.new())
  end

  defp call_function(func_name, args, bindings) do
    functions = Map.get(bindings, :functions, %{})
    func_atom = String.to_existing_atom(func_name)

    case Map.get(functions, func_atom) do
      nil -> false
      fun when is_function(fun) -> apply(fun, args)
    end
  rescue
    ArgumentError -> false
  end

  defp has_role?(subject, role, rules, visited) do
    if MapSet.member?(visited, {subject, role}) do
      false
    else
      # Direct role assignment
      if [subject, role] in rules do
        true
      else
        # Check transitive roles
        visited = MapSet.put(visited, {subject, role})

        rules
        |> Enum.filter(fn [s | _] -> s == subject end)
        |> Enum.any?(fn [_, intermediate_role | _] ->
          intermediate_role == role or has_role?(intermediate_role, role, rules, visited)
        end)
      end
    end
  end

  # ============================================================================
  # Variable Resolution
  # ============================================================================

  defp resolve_variable("r." <> attr, bindings) do
    request = Map.get(bindings, :request, [])
    request_attrs = Map.get(bindings, :request_attrs, [:sub, :obj, :act])

    idx = Enum.find_index(request_attrs, &(to_string(&1) == attr))

    if idx, do: Enum.at(request, idx, ""), else: ""
  end

  defp resolve_variable("p." <> attr, bindings) do
    policy = Map.get(bindings, :policy, [])
    policy_attrs = Map.get(bindings, :policy_attrs, [:sub, :obj, :act])

    idx = Enum.find_index(policy_attrs, &(to_string(&1) == attr))

    if idx, do: Enum.at(policy, idx, ""), else: ""
  end

  defp resolve_variable(value, _bindings), do: value

  # ============================================================================
  # Bindings Builder
  # ============================================================================

  defp build_bindings(request, policy, groupings, functions, context) do
    %{
      request: normalize_values(request),
      policy: normalize_values(policy),
      request_attrs: [:sub, :obj, :act],
      policy_attrs: [:sub, :obj, :act],
      groupings: groupings,
      functions: functions,
      context: context
    }
  end

  defp normalize_values(list) when is_list(list) do
    Enum.map(list, fn
      v when is_atom(v) -> to_string(v)
      v when is_binary(v) -> v
      v when is_integer(v) -> to_string(v)
      %{id: id} -> "user:#{id}"
      v -> inspect(v)
    end)
  end
end
