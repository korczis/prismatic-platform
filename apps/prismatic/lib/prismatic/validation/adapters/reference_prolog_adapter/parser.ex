defmodule Prismatic.Validation.Adapters.ReferencePrologAdapter.Parser do
  @moduledoc """
  Simple Prolog-style parser for facts and rules.

  Supports basic Prolog syntax:
  - Facts: `company(navigara, active)`
  - Rules: `valid_company(X) :- company(X, active)`
  - Variables: Start with uppercase or underscore
  - Atoms: Start with lowercase
  """

  @type fact :: {atom(), [term()]}
  @type rule :: {atom(), [term()], [fact()]}

  @doc """
  Parse a fact string into internal representation.

  ## Examples

      iex> parse_fact("company(navigara, active)")
      {:company, [:navigara, :active]}

      iex> parse_fact("ico(navigara, 21893641)")
      {:ico, [:navigara, 21893641]}
  """
  @spec parse_fact(String.t()) :: fact()
  def parse_fact(fact_string) when is_binary(fact_string) do
    fact_string = String.trim(fact_string)

    # Match: predicate(arg1, arg2, ...) or just predicate
    cond do
      # predicate with arguments
      String.contains?(fact_string, "(") ->
        case Regex.run(~r/^(\w+)\((.*)\)$/, fact_string) do
          [_, predicate, args_str] ->
            predicate_atom = String.to_atom(predicate)
            args = if String.trim(args_str) == "", do: [], else: parse_args(args_str)
            {predicate_atom, args}

          nil ->
            raise ArgumentError, "Invalid fact format: #{fact_string}"
        end

      # just predicate (no args) - must be valid identifier
      Regex.match?(~r/^\w+$/, fact_string) ->
        {String.to_atom(fact_string), []}

      # Invalid syntax
      true ->
        raise ArgumentError, "Invalid fact format: #{fact_string}"
    end
  end

  @doc """
  Parse a rule string into internal representation.

  ## Examples

      iex> parse_rule("valid_company(X) :- company(X, active)")
      {:valid_company, [:X], [{:company, [:X, :active]}]}
  """
  @spec parse_rule(String.t()) :: rule()
  def parse_rule(rule_string) when is_binary(rule_string) do
    rule_string = String.trim(rule_string)

    # Match: head :- body
    case String.split(rule_string, ":-", parts: 2) do
      [head_str, body_str] ->
        head = parse_fact(String.trim(head_str))
        {head_pred, head_args} = head

        # Parse body (comma-separated facts) - need smart split that respects parentheses
        body_facts =
          body_str
          |> split_respecting_parens()
          |> Enum.map(&String.trim/1)
          |> Enum.map(&parse_fact/1)

        {head_pred, head_args, body_facts}

      _ ->
        raise ArgumentError, "Invalid rule format (missing :-): #{rule_string}"
    end
  end

  ## Private Helpers

  defp parse_args(args_str) do
    args_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&parse_term/1)
  end

  defp parse_term(term_str) do
    term_str = String.trim(term_str)

    cond do
      # Variable (uppercase or underscore)
      Regex.match?(~r/^[A-Z_]/, term_str) ->
        String.to_atom(term_str)

      # Integer
      Regex.match?(~r/^\d+$/, term_str) ->
        String.to_integer(term_str)

      # Float
      Regex.match?(~r/^\d+\.\d+$/, term_str) ->
        String.to_float(term_str)

      # String (quoted)
      Regex.match?(~r/^".*"$/, term_str) ->
        String.slice(term_str, 1..-2//1)

      # Atom (lowercase)
      true ->
        String.to_atom(term_str)
    end
  end

  # Split string by commas but only at parenthesis depth 0.
  # Correctly handles nested parentheses when splitting comma-separated facts in rule bodies.
  defp split_respecting_parens(str) do
    str
    |> String.graphemes()
    |> Enum.reduce({[], "", 0}, fn char, {parts, current, depth} ->
      case char do
        "(" ->
          {parts, current <> char, depth + 1}

        ")" ->
          {parts, current <> char, depth - 1}

        "," when depth == 0 ->
          # Split here - add current part and reset
          {parts ++ [current], "", 0}

        _ ->
          {parts, current <> char, depth}
      end
    end)
    |> then(fn {parts, last_part, _depth} ->
      # Add the last part
      if last_part != "", do: parts ++ [last_part], else: parts
    end)
  end
end
