defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapter.Parser do
  @moduledoc """
  Parser for simplified Lean4 theorem and proof syntax.

  Supports basic Lean4 syntax:
  - Theorems: `theorem add_comm (a b : Nat) : a + b = b + a`
  - Proofs: `by simp [Nat.add_comm]`
  - Types: Nat, Bool, Prop, function types (→)
  """

  @type theorem :: {name :: atom(), args :: [{atom(), type_expr()}], type :: type_expr()}
  @type proof :: {tactic :: atom(), args :: [String.t()]}
  @type type_expr :: atom() | {atom(), type_expr(), type_expr()}

  @doc """
  Parse a theorem declaration.

  ## Examples

      iex> parse_theorem("theorem test (x : Nat) : x = x")
      {:test, [{:x, :Nat}], {:eq, :x, :x}}

      iex> parse_theorem("theorem add_comm (a b : Nat) : a + b = b + a")
      {:add_comm, [{:a, :Nat}, {:b, :Nat}], {:eq, {:add, :a, :b}, {:add, :b, :a}}}
  """
  @spec parse_theorem(String.t()) :: theorem()
  def parse_theorem(theorem_string) when is_binary(theorem_string) do
    theorem_string = String.trim(theorem_string)

    # Match: theorem name ...rest
    case Regex.run(~r/^theorem\s+(\w+)\s+(.+)$/, theorem_string) do
      [_, name, rest] ->
        name_atom = String.to_atom(name)

        # Find the last ":" that's not inside parentheses
        # This separates args from type
        {args_str, type_str} = split_at_last_colon_outside_parens(rest)

        args = parse_args(args_str)
        type_expr = parse_type_expr(String.trim(type_str))
        {name_atom, args, type_expr}

      nil ->
        raise ArgumentError, "Invalid theorem format: #{theorem_string}"
    end
  end

  @doc """
  Parse a proof term.

  ## Examples

      iex> parse_proof("by refl")
      {:refl, []}

      iex> parse_proof("by simp [Nat.add_comm]")
      {:simp, ["Nat.add_comm"]}
  """
  @spec parse_proof(String.t()) :: proof()
  def parse_proof(proof_string) when is_binary(proof_string) do
    proof_string = String.trim(proof_string)

    # Match: by tactic or by tactic [args]
    case Regex.run(~r/^by\s+(\w+)(?:\s*\[(.+)\])?$/, proof_string) do
      [_, tactic] ->
        {String.to_atom(tactic), []}

      [_, tactic, args_str] ->
        tactic_atom = String.to_atom(tactic)
        args = String.split(args_str, ",") |> Enum.map(&String.trim/1)
        {tactic_atom, args}

      nil ->
        raise ArgumentError, "Invalid proof format: #{proof_string}"
    end
  end

  ## Private Helpers

  # Split string at the last ":" that's not inside parentheses
  defp split_at_last_colon_outside_parens(str) do
    # Find all colons and their positions, track parenthesis depth
    str
    |> String.graphemes()
    |> Enum.with_index()
    |> Enum.reduce({0, nil}, fn {char, idx}, {depth, last_colon_idx} ->
      case char do
        "(" -> {depth + 1, last_colon_idx}
        ")" -> {depth - 1, last_colon_idx}
        ":" when depth == 0 -> {depth, idx}
        _ -> {depth, last_colon_idx}
      end
    end)
    |> case do
      {_, nil} ->
        raise ArgumentError, "No ':' found to separate args from type"

      {_, idx} ->
        args = String.slice(str, 0, idx) |> String.trim()
        type = String.slice(str, (idx + 1)..-1//1) |> String.trim()
        {args, type}
    end
  end

  # Parse theorem arguments: (a b : Nat) or (x : Bool) (y : Nat)
  defp parse_args(args_str) do
    args_str
    |> extract_arg_groups()
    |> Enum.flat_map(&parse_arg_group/1)
  end

  defp extract_arg_groups(args_str) do
    # Extract groups like "(a b : Nat)" or "(x : Bool)"
    Regex.scan(~r/\(([^)]+)\)/, args_str)
    |> Enum.map(fn [_, group] -> group end)
  end

  defp parse_arg_group(group) do
    # Parse "a b : Nat" into [{:a, :Nat}, {:b, :Nat}]
    case String.split(group, ":") do
      [vars_str, type_str] ->
        type_atom = String.trim(type_str) |> String.to_atom()

        vars_str
        |> String.split()
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.map(fn var -> {String.to_atom(var), type_atom} end)

      _ ->
        []
    end
  end

  # Parse type expressions
  defp parse_type_expr(type_str) do
    type_str = String.trim(type_str)

    cond do
      # Equality: a = b
      String.contains?(type_str, "=") ->
        parse_equality(type_str)

      # Function type: A → B
      String.contains?(type_str, "→") or String.contains?(type_str, "->") ->
        parse_arrow_type(type_str)

      # Simple type: Nat, Bool, Prop
      true ->
        parse_simple_type(type_str)
    end
  end

  defp parse_equality(type_str) do
    case String.split(type_str, "=", parts: 2) do
      [left, right] ->
        {:eq, parse_expr(String.trim(left)), parse_expr(String.trim(right))}

      _ ->
        raise ArgumentError, "Invalid equality: #{type_str}"
    end
  end

  defp parse_arrow_type(type_str) do
    separator = if String.contains?(type_str, "→"), do: "→", else: "->"

    case String.split(type_str, separator, parts: 2) do
      [left, right] ->
        {:arrow, parse_type_expr(String.trim(left)), parse_type_expr(String.trim(right))}

      _ ->
        raise ArgumentError, "Invalid arrow type: #{type_str}"
    end
  end

  defp parse_simple_type(type_str) do
    String.to_atom(type_str)
  end

  # Parse expressions (for equality)
  defp parse_expr(expr_str) do
    expr_str = String.trim(expr_str)

    cond do
      # Binary operation: a + b, a * b
      String.contains?(expr_str, "+") ->
        parse_binary_op(expr_str, "+", :add)

      String.contains?(expr_str, "*") ->
        parse_binary_op(expr_str, "*", :mul)

      # Variable or constant
      true ->
        String.to_atom(expr_str)
    end
  end

  defp parse_binary_op(expr_str, op, op_atom) do
    case String.split(expr_str, op, parts: 2) do
      [left, right] ->
        {op_atom, parse_expr(String.trim(left)), parse_expr(String.trim(right))}

      _ ->
        String.to_atom(expr_str)
    end
  end
end
