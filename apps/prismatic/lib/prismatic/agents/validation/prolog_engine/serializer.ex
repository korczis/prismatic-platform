defmodule Prismatic.Agents.Validation.PrologEngine.Serializer do
  @moduledoc """
  Serializes Elixir data structures to Prolog fact format.

  This module handles the conversion of Elixir terms to valid Prolog syntax,
  ensuring proper escaping and type handling for safe Prolog execution.

  ## Supported Types

  - **Atoms**: Converted to Prolog atoms with proper escaping
  - **Strings**: Converted to Prolog strings with quote escaping
  - **Numbers**: Integers and floats passed through directly
  - **Lists**: Converted to Prolog lists
  - **Tuples**: Converted to Prolog compound terms
  - **Maps**: Converted to Prolog compound terms with key-value pairs

  ## Examples

      iex> Serializer.serialize_fact({:person, "alice"})
      "person(alice)"

      iex> Serializer.serialize_fact({:parent, "alice", "bob"})
      "parent(alice, bob)"

      iex> Serializer.serialize_fact("person(alice)")
      "person(alice)"

      iex> Serializer.serialize_term(%{name: "alice", age: 30})
      "fact(name=alice, age=30)"
  """

  @doc """
  Serializes an Elixir term to a Prolog fact string.

  ## Parameters

  - `term` - Elixir term to serialize (tuple, string, or other supported type)

  ## Returns

  String representation of the Prolog fact

  ## Examples

      iex> serialize_fact({:person, "alice"})
      "person(alice)"

      iex> serialize_fact("person(alice)")
      "person(alice)"
  """
  @spec serialize_fact(term()) :: String.t()
  def serialize_fact(term) when is_binary(term) do
    # Already a string, assume it's valid Prolog
    term
  end

  @spec serialize_fact(term()) :: term()
  def serialize_fact(term) when is_tuple(term) do
    case tuple_size(term) do
      0 ->
        "()"

      1 ->
        {functor} = term
        "#{serialize_atom(functor)}"

      _ ->
        [functor | args] = Tuple.to_list(term)
        functor_str = serialize_atom(functor)
        args_str = args |> Enum.map(&serialize_term/1) |> Enum.join(", ")
        "#{functor_str}(#{args_str})"
    end
  end

  @spec serialize_fact(term()) :: term()
  def serialize_fact(term) do
    serialize_term(term)
  end

  @doc """
  Serializes an Elixir term to Prolog syntax.

  ## Parameters

  - `term` - Elixir term to serialize

  ## Returns

  String representation in Prolog syntax

  ## Examples

      iex> serialize_term("alice")
      "alice"

      iex> serialize_term(42)
      "42"

      iex> serialize_term([:a, :b, :c])
      "[a, b, c]"
  """
  @spec serialize_term(term()) :: String.t()
  def serialize_term(term) when is_atom(term) do
    serialize_atom(term)
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(term) when is_binary(term) do
    serialize_string(term)
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(term) when is_integer(term) do
    Integer.to_string(term)
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(term) when is_float(term) do
    Float.to_string(term)
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(term) when is_list(term) do
    elements = Enum.map(term, &serialize_term/1)
    "[#{Enum.join(elements, ", ")}]"
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(term) when is_tuple(term) do
    case tuple_size(term) do
      0 ->
        "()"

      1 ->
        {element} = term
        serialize_term(element)

      _ ->
        [functor | args] = Tuple.to_list(term)
        functor_str = serialize_atom(functor)
        args_str = args |> Enum.map(&serialize_term/1) |> Enum.join(", ")
        "#{functor_str}(#{args_str})"
    end
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(term) when is_map(term) do
    # Convert map to compound term with key-value pairs
    pairs =
      term
      |> Enum.map(fn {key, value} ->
        "#{serialize_term(key)}=#{serialize_term(value)}"
      end)
      |> Enum.join(", ")

    "fact(#{pairs})"
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(term) when is_boolean(term) do
    if term, do: "true", else: "false"
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(nil) do
    "null"
  end

  @spec serialize_term(term()) :: term()
  def serialize_term(term) do
    # Fallback for unknown types
    inspect(term)
  end

  @doc """
  Serializes a list of facts for batch assertion.

  ## Parameters

  - `facts` - List of Elixir terms to serialize

  ## Returns

  List of Prolog fact strings

  ## Examples

      iex> serialize_facts([{:person, "alice"}, {:person, "bob"}])
      ["person(alice)", "person(bob)"]
  """
  @spec serialize_facts([term()]) :: [String.t()]
  def serialize_facts(facts) when is_list(facts) do
    Enum.map(facts, &serialize_fact/1)
  end

  ## Private Functions

  defp serialize_atom(atom) when is_atom(atom) do
    atom_str = Atom.to_string(atom)

    # Check if atom needs quoting (contains special characters or starts with uppercase)
    if needs_quoting?(atom_str) do
      "'#{escape_quotes(atom_str)}'"
    else
      atom_str
    end
  end

  defp serialize_atom(term) do
    serialize_term(term)
  end

  defp serialize_string(string) when is_binary(string) do
    # Check if string looks like a Prolog atom (lowercase, no spaces, no special chars)
    if looks_like_atom?(string) do
      string
    else
      # Quote as string
      "\"#{escape_quotes(string)}\""
    end
  end

  defp needs_quoting?(atom_str) do
    # Prolog atoms need quoting if they:
    # - Start with uppercase letter
    # - Contain spaces or special characters
    # - Are Prolog keywords
    String.match?(atom_str, ~r/^[A-Z]/) or
      String.match?(atom_str, ~r/[^a-zA-Z0-9_]/) or
      atom_str in prolog_keywords()
  end

  defp looks_like_atom?(string) do
    # Simple heuristic: lowercase start, alphanumeric + underscore only
    String.match?(string, ~r/^[a-z][a-zA-Z0-9_]*$/)
  end

  defp escape_quotes(string) do
    string
    # Escape backslashes first
    |> String.replace("\\", "\\\\")
    # Escape single quotes
    |> String.replace("'", "\\'")
    # Escape double quotes
    |> String.replace("\"", "\\\"")
  end

  defp prolog_keywords do
    [
      "is",
      "not",
      "and",
      "or",
      "if",
      "then",
      "else",
      "true",
      "false",
      "fail",
      "cut",
      "call",
      "findall",
      "bagof",
      "setof",
      "assert",
      "retract",
      "abolish"
    ]
  end

  @doc """
  Validates that a serialized fact is syntactically correct Prolog.

  ## Parameters

  - `fact_string` - Serialized Prolog fact string

  ## Returns

  - `{:ok, fact_string}` if valid
  - `{:error, reason}` if invalid

  ## Examples

      iex> validate_fact("person(alice)")
      {:ok, "person(alice)"}

      iex> validate_fact("person(")
      {:error, :invalid_syntax}
  """
  @spec validate_fact(String.t()) :: {:ok, String.t()} | {:error, atom()}
  def validate_fact(fact_string) when is_binary(fact_string) do
    # Basic syntax validation
    cond do
      String.trim(fact_string) == "" ->
        {:error, :empty_fact}

      not balanced_parentheses?(fact_string) ->
        {:error, :unbalanced_parentheses}

      not valid_prolog_syntax?(fact_string) ->
        {:error, :invalid_syntax}

      true ->
        {:ok, fact_string}
    end
  end

  defp balanced_parentheses?(string) do
    string
    |> String.graphemes()
    |> Enum.reduce_while(0, fn
      "(", acc -> {:cont, acc + 1}
      ")", acc when acc > 0 -> {:cont, acc - 1}
      ")", _acc -> {:halt, -1}
      _, acc -> {:cont, acc}
    end)
    |> case do
      0 -> true
      _ -> false
    end
  end

  defp valid_prolog_syntax?(string) do
    # Basic syntax checks
    not String.contains?(string, [";;", ",,", "()", ")("])
  end
end
