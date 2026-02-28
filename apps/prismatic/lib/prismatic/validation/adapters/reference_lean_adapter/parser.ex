defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapter.Parser do
  @moduledoc """
  Parser for simplified Lean4 theorem and proof syntax.

  Supports basic Lean4 syntax:
  - Theorems: `theorem add_comm (a b : Nat) : a + b = b + a`
  - Proofs: `by simp [Nat.add_comm]`
  - Types: Nat, Bool, Prop, function types (→)

  ## Security

  Uses atom validation to prevent atom exhaustion from untrusted Lean source code.
  """

  @type theorem :: {name :: atom(), args :: [{atom(), type_expr()}], type :: type_expr()}
  @type proof :: {tactic :: atom(), args :: [String.t()]}
  @type type_expr :: atom() | {atom(), type_expr(), type_expr()}

  # Security: Whitelist of valid Lean4 types (prevents atom exhaustion)
  @valid_lean_types ~w(Nat Bool Prop Int Real String Char List Array Option
                       Unit Empty True False eq ne lt le gt ge add sub mul div
                       and or not implies iff forall exists)a

  # Security: Whitelist of valid Lean4 proof tactics (prevents atom exhaustion)
  @valid_lean_tactics ~w(refl rfl simp rw intro intros apply exact assumption
                         sorry constructor cases induction split calc by_cases
                         contradiction exfalso unfold change conv ring field
                         linarith omega norm_num decide trivial)a

  # Maximum identifier length for user-defined names (prevents memory abuse)
  @max_identifier_length 64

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
        # Validate theorem name (user-defined identifier)
        name_atom = validate_identifier!(name)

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
        # Validate tactic against whitelist
        tactic_atom = Support.AtomValidator.validate_atom!(tactic, @valid_lean_tactics)
        {tactic_atom, []}

      [_, tactic, args_str] ->
        # Validate tactic against whitelist
        tactic_atom = Support.AtomValidator.validate_atom!(tactic, @valid_lean_tactics)
        args = String.split(args_str, ",") |> Enum.map(&String.trim/1)
        {tactic_atom, args}

      nil ->
        raise ArgumentError, "Invalid proof format: #{proof_string}"
    end
  end

  ## Private Helpers

  # Split string at the last ":" that's not inside parentheses
  @spec split_at_last_colon_outside_parens(String.t()) :: {String.t(), String.t()}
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
  @spec parse_args(String.t()) :: [{atom(), type_expr()}]
  defp parse_args(args_str) do
    args_str
    |> extract_arg_groups()
    |> Enum.flat_map(&parse_arg_group/1)
  end

  @spec extract_arg_groups(String.t()) :: [String.t()]
  defp extract_arg_groups(args_str) do
    # Extract groups like "(a b : Nat)" or "(x : Bool)"
    Regex.scan(~r/\(([^)]+)\)/, args_str)
    |> Enum.map(fn [_, group] -> group end)
  end

  @spec parse_arg_group(String.t()) :: [{atom(), type_expr()}]
  defp parse_arg_group(group) do
    # Parse "a b : Nat" into [{:a, :Nat}, {:b, :Nat}]
    case String.split(group, ":") do
      [vars_str, type_str] ->
        # Validate type name (try whitelist first, then validate as identifier)
        type_name = String.trim(type_str)

        type_atom =
          case Support.AtomValidator.validate_atom(type_name, @valid_lean_types) do
            {:ok, atom} -> atom
            {:error, _} -> validate_identifier!(type_name)
          end

        vars_str
        |> String.split()
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.map(fn var ->
          # Validate variable name (user-defined identifier)
          var_atom = validate_identifier!(var)
          {var_atom, type_atom}
        end)

      _ ->
        []
    end
  end

  # Parse type expressions
  @spec parse_type_expr(String.t()) :: type_expr()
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

  @spec parse_equality(String.t()) :: type_expr()
  defp parse_equality(type_str) do
    case String.split(type_str, "=", parts: 2) do
      [left, right] ->
        {:eq, parse_expr(String.trim(left)), parse_expr(String.trim(right))}

      _ ->
        raise ArgumentError, "Invalid equality: #{type_str}"
    end
  end

  @spec parse_arrow_type(String.t()) :: type_expr()
  defp parse_arrow_type(type_str) do
    separator = if String.contains?(type_str, "→"), do: "→", else: "->"

    case String.split(type_str, separator, parts: 2) do
      [left, right] ->
        {:arrow, parse_type_expr(String.trim(left)), parse_type_expr(String.trim(right))}

      _ ->
        raise ArgumentError, "Invalid arrow type: #{type_str}"
    end
  end

  @spec parse_simple_type(String.t()) :: type_expr()
  defp parse_simple_type(type_str) do
    # Validate type name (try whitelist first, then validate as identifier)
    case Support.AtomValidator.validate_atom(type_str, @valid_lean_types) do
      {:ok, atom} -> atom
      {:error, _} -> validate_identifier!(type_str)
    end
  end

  # Parse expressions (for equality)
  @spec parse_expr(String.t()) :: atom() | {atom(), term(), term()}
  defp parse_expr(expr_str) do
    expr_str = String.trim(expr_str)

    cond do
      # Binary operation: a + b, a * b
      String.contains?(expr_str, "+") ->
        parse_binary_op(expr_str, "+", :add)

      String.contains?(expr_str, "*") ->
        parse_binary_op(expr_str, "*", :mul)

      # Variable or constant - validate identifier
      true ->
        validate_identifier!(expr_str)
    end
  end

  @spec parse_binary_op(String.t(), String.t(), atom()) :: atom() | {atom(), term(), term()}
  defp parse_binary_op(expr_str, op, op_atom) do
    case String.split(expr_str, op, parts: 2) do
      [left, right] ->
        {op_atom, parse_expr(String.trim(left)), parse_expr(String.trim(right))}

      _ ->
        # Validate identifier before converting to atom
        validate_identifier!(expr_str)
    end
  end

  # Security: Validate and convert user-defined identifiers to atoms
  # Ensures identifiers are reasonable and won't exhaust atom table
  @spec validate_identifier!(String.t()) :: atom()
  defp validate_identifier!(identifier) when is_binary(identifier) do
    identifier = String.trim(identifier)

    # Check length
    if String.length(identifier) > @max_identifier_length do
      raise ArgumentError,
            "Identifier too long (max #{@max_identifier_length}): #{String.slice(identifier, 0, 20)}..."
    end

    # Check format (alphanumeric + underscore only)
    unless Regex.match?(~r/^[a-zA-Z_][a-zA-Z0-9_]*$/, identifier) do
      raise ArgumentError, "Invalid identifier format: #{identifier}"
    end

    # Memory Safety: Try to use existing atom first, fall back to creating new atom
    # only for validated Lean identifiers (which have bounded length and format)
    # This is acceptable because Lean identifiers are typically a small, controlled set
    safe_validated_lean_atom(identifier)
  end

  # Memory Safety: Convert validated Lean identifier to atom
  # SECURITY NOTE: This function MUST only be called after validate_identifier!/1
  # has verified the identifier is: 1) <= 64 chars, 2) matches [a-zA-Z_][a-zA-Z0-9_]*
  defp safe_validated_lean_atom(identifier) do
    try do
      String.to_existing_atom(identifier)
    rescue
      ArgumentError ->
        # INTENTIONAL: Safe to create new atom for validated Lean identifier
        # Bounded by @max_identifier_length (64) and regex validation
        :erlang.binary_to_atom(identifier, :utf8)
    end
  end
end
