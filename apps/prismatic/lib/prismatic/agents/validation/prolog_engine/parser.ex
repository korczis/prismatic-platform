defmodule Prismatic.Agents.Validation.PrologEngine.Parser do
  @moduledoc """
  Parses Prolog query results and converts them to Elixir data structures.

  This module handles the conversion of Prolog query results back to Elixir
  terms, including variable bindings, compound terms, and lists.

  ## Features

  - **Variable Binding Parsing**: Extract variable assignments from solutions
  - **Term Parsing**: Convert Prolog terms to Elixir equivalents
  - **Type Inference**: Automatically detect and convert data types
  - **Error Handling**: Graceful handling of malformed Prolog output
  - **Memory Safety**: Whitelist-based atom creation to prevent atom table exhaustion

  ## Examples

      iex> Parser.parse_bindings("X = alice, Y = bob")
      %{"X" => "alice", "Y" => "bob"}

      iex> Parser.parse_term("person(alice)")
      {:person, "alice"}

      iex> Parser.parse_solutions(["X = alice", "X = bob"])
      [%{"X" => "alice"}, %{"X" => "bob"}]

  ## Memory Safety

  This parser uses whitelisted atoms and `String.to_existing_atom/1` to prevent
  unbounded atom creation. Unknown functors and atoms are kept as strings to prevent
  memory leaks from user-supplied Prolog code.
  """

  # Common Prolog predicates and functors (whitelist for memory safety)
  @valid_functors ~w(
    person parent child sibling spouse ancestor descendant
    knows likes works_at lives_in born_in
    male female human
    true false nil
    and or not implies
    fact rule query
    head body goal clause
  )a

  # Common Prolog atoms that we allow to be created
  @valid_atoms ~w(
    true false nil
    yes no
    success failure
    ok error
  )a

  # String versions of valid atoms for safe conversion
  @valid_atom_strings ~w(
    true false nil
    yes no
    success failure
    ok error
  )

  @doc """
  Parses a Prolog variable binding string into an Elixir map.

  ## Parameters

  - `binding_string` - String containing variable bindings (e.g., "X = alice, Y = bob")

  ## Returns

  Map with variable names as keys and their values

  ## Examples

      iex> parse_bindings("X = alice, Y = bob")
      %{"X" => "alice", "Y" => "bob"}

      iex> parse_bindings("X = 42")
      %{"X" => 42}

      iex> parse_bindings("")
      %{}
  """
  @spec parse_bindings(String.t()) :: map()
  def parse_bindings(binding_string) when is_binary(binding_string) do
    binding_string
    |> String.trim()
    |> case do
      "" -> %{}
      bindings -> parse_binding_pairs(bindings)
    end
  end

  def parse_bindings(_), do: %{}

  @doc """
  Parses a single Prolog term into an Elixir equivalent.

  ## Parameters

  - `term_string` - String representation of a Prolog term

  ## Returns

  Elixir term equivalent

  ## Examples

      iex> parse_term("alice")
      "alice"

      iex> parse_term("42")
      42

      iex> parse_term("person(alice)")
      {:person, "alice"}

      iex> parse_term("[a, b, c]")
      ["a", "b", "c"]
  """
  @spec parse_term(String.t()) :: term()
  def parse_term(term_string) when is_binary(term_string) do
    term_string
    |> String.trim()
    |> do_parse_term()
  end

  @doc """
  Parses a list of Prolog solutions into Elixir maps.

  ## Parameters

  - `solutions` - List of solution strings from Prolog

  ## Returns

  List of maps containing variable bindings

  ## Examples

      iex> parse_solutions(["X = alice", "X = bob"])
      [%{"X" => "alice"}, %{"X" => "bob"}]
  """
  @spec parse_solutions([String.t()]) :: [map()]
  def parse_solutions(solutions) when is_list(solutions) do
    Enum.map(solutions, &parse_bindings/1)
  end

  @doc """
  Parses Prolog error messages into structured error information.

  ## Parameters

  - `error_string` - Prolog error message string

  ## Returns

  Structured error map with type and details

  ## Examples

      iex> parse_error("ERROR: Syntax error: Unexpected end of file")
      %{type: :syntax_error, message: "Unexpected end of file"}
  """
  @spec parse_error(String.t()) :: map()
  def parse_error(error_string) when is_binary(error_string) do
    error_string
    |> String.trim()
    |> extract_error_info()
  end

  ## Private Functions

  defp parse_binding_pairs(bindings_string) do
    bindings_string
    |> split_bindings()
    |> Enum.reduce(%{}, fn binding, acc ->
      case parse_single_binding(binding) do
        {var, value} -> Map.put(acc, var, value)
        nil -> acc
      end
    end)
  end

  defp split_bindings(bindings_string) do
    # Split on commas, but be careful about commas inside compound terms
    bindings_string
    |> split_respecting_nesting(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_single_binding(binding_string) do
    case String.split(binding_string, "=", parts: 2) do
      [var, value] ->
        var_name = String.trim(var)
        parsed_value = parse_term(String.trim(value))
        {var_name, parsed_value}

      _ ->
        nil
    end
  end

  defp do_parse_term(term_string) do
    cond do
      # Empty or whitespace
      String.trim(term_string) == "" ->
        nil

      # Numbers
      is_number_string?(term_string) ->
        parse_number(term_string)

      # Quoted strings
      is_quoted_string?(term_string) ->
        parse_quoted_string(term_string)

      # Lists
      is_list_string?(term_string) ->
        parse_list(term_string)

      # Compound terms
      is_compound_term?(term_string) ->
        parse_compound_term(term_string)

      # Atoms
      true ->
        parse_atom(term_string)
    end
  end

  defp is_number_string?(string) do
    String.match?(string, ~r/^-?\d+(\.\d+)?$/)
  end

  defp parse_number(string) do
    if String.contains?(string, ".") do
      String.to_float(string)
    else
      String.to_integer(string)
    end
  end

  defp is_quoted_string?(string) do
    (String.starts_with?(string, "\"") and String.ends_with?(string, "\"")) or
      (String.starts_with?(string, "'") and String.ends_with?(string, "'"))
  end

  defp parse_quoted_string(string) do
    string
    # Remove quotes
    |> String.slice(1..-2//-1)
    |> unescape_string()
  end

  defp unescape_string(string) do
    string
    |> String.replace("\\\"", "\"")
    |> String.replace("\\'", "'")
    |> String.replace("\\\\", "\\")
  end

  defp is_list_string?(string) do
    String.starts_with?(string, "[") and String.ends_with?(string, "]")
  end

  defp parse_list(string) do
    # Remove brackets
    inner = String.slice(string, 1..-2//-1)

    if String.trim(inner) == "" do
      []
    else
      inner
      |> split_respecting_nesting(",")
      |> Enum.map(&String.trim/1)
      |> Enum.map(&parse_term/1)
    end
  end

  defp is_compound_term?(string) do
    String.contains?(string, "(") and String.ends_with?(string, ")")
  end

  defp parse_compound_term(string) do
    case extract_functor_and_args(string) do
      {functor, []} ->
        # Safe atom conversion with whitelist
        safe_atom_from_string(functor, @valid_functors)

      {functor, args} ->
        # Safe atom conversion for functor
        functor_atom = safe_atom_from_string(functor, @valid_functors)
        parsed_args = Enum.map(args, &parse_term/1)

        # Only create tuple if functor is a valid atom
        if is_atom(functor_atom) do
          List.to_tuple([functor_atom | parsed_args])
        else
          # Keep as string if functor not whitelisted (safer than creating atoms)
          {functor, parsed_args}
        end

      nil ->
        string
    end
  end

  defp extract_functor_and_args(string) do
    case String.split(string, "(", parts: 2) do
      [functor, args_with_paren] ->
        functor = String.trim(functor)
        # Remove closing paren
        args_string = String.slice(args_with_paren, 0..-2//-1)

        args =
          if String.trim(args_string) == "" do
            []
          else
            args_string
            |> split_respecting_nesting(",")
            |> Enum.map(&String.trim/1)
          end

        {functor, args}

      _ ->
        nil
    end
  end

  defp parse_atom(string) do
    trimmed = String.trim(string)

    cond do
      trimmed == "true" ->
        true

      trimmed == "false" ->
        false

      trimmed == "null" ->
        nil

      # Safe atom conversion with whitelist
      String.match?(trimmed, ~r/^[a-z][a-zA-Z0-9_]*$/) ->
        safe_atom_from_string(trimmed, @valid_atoms)

      # Keep as string if not a valid atom
      true ->
        trimmed
    end
  end

  # Safe atom conversion helper - prevents unbounded atom creation
  defp safe_atom_from_string(string, whitelist) do
    try do
      # First try to convert to existing atom
      existing_atom = String.to_existing_atom(string)

      # Check if it's in the whitelist
      if existing_atom in whitelist do
        existing_atom
      else
        # Return as string if not whitelisted
        string
      end
    rescue
      ArgumentError ->
        # Atom doesn't exist yet - check if we should create it
        if string in @valid_atom_strings do
          # Only create atom if it's in our whitelist
          # This is safe because whitelist is compile-time constant
          String.to_existing_atom(string)
        else
          # Return as string to prevent atom table exhaustion
          string
        end
    end
  end

  defp split_respecting_nesting(string, delimiter) do
    string
    |> String.graphemes()
    |> split_with_nesting(delimiter, [], [], 0, 0)
  end

  defp split_with_nesting([], _delimiter, current, acc, _paren_depth, _bracket_depth) do
    if current != [] do
      [current |> Enum.reverse() |> Enum.join("") | acc]
    else
      acc
    end
    |> Enum.reverse()
  end

  defp split_with_nesting([char | rest], delimiter, current, acc, paren_depth, bracket_depth) do
    cond do
      char == "(" ->
        split_with_nesting(rest, delimiter, [char | current], acc, paren_depth + 1, bracket_depth)

      char == ")" ->
        split_with_nesting(rest, delimiter, [char | current], acc, paren_depth - 1, bracket_depth)

      char == "[" ->
        split_with_nesting(rest, delimiter, [char | current], acc, paren_depth, bracket_depth + 1)

      char == "]" ->
        split_with_nesting(rest, delimiter, [char | current], acc, paren_depth, bracket_depth - 1)

      char == delimiter and paren_depth == 0 and bracket_depth == 0 ->
        new_acc = [current |> Enum.reverse() |> Enum.join("") | acc]
        split_with_nesting(rest, delimiter, [], new_acc, paren_depth, bracket_depth)

      true ->
        split_with_nesting(rest, delimiter, [char | current], acc, paren_depth, bracket_depth)
    end
  end

  defp extract_error_info(error_string) do
    cond do
      String.contains?(error_string, "Syntax error") ->
        %{type: :syntax_error, message: extract_error_message(error_string)}

      String.contains?(error_string, "Type error") ->
        %{type: :type_error, message: extract_error_message(error_string)}

      String.contains?(error_string, "Existence error") ->
        %{type: :existence_error, message: extract_error_message(error_string)}

      String.contains?(error_string, "Permission error") ->
        %{type: :permission_error, message: extract_error_message(error_string)}

      String.contains?(error_string, "Timeout") ->
        %{type: :timeout, message: "Query execution timed out"}

      true ->
        %{type: :unknown_error, message: error_string}
    end
  end

  defp extract_error_message(error_string) do
    error_string
    |> String.split(":")
    |> List.last()
    |> String.trim()
  end

  @doc """
  Validates that a parsed term is well-formed.

  ## Parameters

  - `term` - Parsed Elixir term

  ## Returns

  - `{:ok, term}` if valid
  - `{:error, reason}` if invalid

  ## Examples

      iex> validate_term({:person, "alice"})
      {:ok, {:person, "alice"}}

      iex> validate_term({})
      {:error, :empty_tuple}
  """
  @spec validate_term(term()) :: {:ok, term()} | {:error, atom()}
  def validate_term(term) do
    cond do
      is_tuple(term) and tuple_size(term) == 0 ->
        {:error, :empty_tuple}

      is_list(term) and not is_proper_list?(term) ->
        {:error, :improper_list}

      true ->
        {:ok, term}
    end
  end

  defp is_proper_list?(list) do
    try do
      _length = length(list)
      true
    rescue
      _ -> false
    end
  end
end
