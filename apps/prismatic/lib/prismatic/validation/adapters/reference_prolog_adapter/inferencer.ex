defmodule Prismatic.Validation.Adapters.ReferencePrologAdapter.Inferencer do
  @moduledoc """
  Forward-chaining inference engine for Prolog-style rules.

  Applies rules to facts to derive new facts until no more inferences can be made.
  """

  alias Prismatic.Validation.Adapters.ReferencePrologAdapter.Unifier

  @type fact :: {atom(), [term()]}
  @type rule :: {atom(), [term()], [fact()]}
  @type state :: %{facts: [fact()], rules: [rule()]}

  @max_iterations 100

  @doc """
  Perform forward chaining inference.

  Applies rules repeatedly until no new facts can be inferred or max iterations reached.

  ## Examples

      state = %{
        facts: [{:company, [:navigara, :active]}],
        rules: [{:valid_company, [:X], [{:company, [:X, :active]}]}]
      }

      new_state = forward_chain(state)
      # new_state.facts will include {:valid_company, [:navigara]}
  """
  @spec forward_chain(state()) :: state()
  def forward_chain(state, iteration \\ 0)

  @spec forward_chain(term(), term()) :: term()
  def forward_chain(state, iteration) when iteration >= @max_iterations do
    # Max iterations reached, return current state
    state
  end

  @spec forward_chain(term(), term()) :: term()
  def forward_chain(state, iteration) do
    initial_fact_count = Enum.count(state.facts)

    # Try to apply each rule
    new_facts =
      Enum.flat_map(state.rules, fn rule ->
        apply_rule(rule, state.facts)
      end)
      |> Enum.uniq()

    # Add new facts to state (avoiding duplicates)
    all_facts = (state.facts ++ new_facts) |> Enum.uniq()

    # If no new facts were added, we're done
    if Enum.count(all_facts) == initial_fact_count do
      state
    else
      # Continue with new facts
      forward_chain(%{state | facts: all_facts}, iteration + 1)
    end
  end

  ## Private Helpers

  defp apply_rule({head_pred, head_args, body_facts}, known_facts) do
    # Try to find substitutions that satisfy all body facts
    substitutions = find_satisfying_substitutions(body_facts, known_facts)

    # For each valid substitution, generate the head fact
    Enum.map(substitutions, fn subst ->
      Unifier.apply_substitution({head_pred, head_args}, subst)
    end)
  end

  defp find_satisfying_substitutions(body_facts, known_facts) do
    # Start with empty substitution
    find_substitutions_recursive(body_facts, known_facts, [%{}])
  end

  defp find_substitutions_recursive([], _known_facts, substitutions) do
    # All body facts satisfied
    substitutions
  end

  defp find_substitutions_recursive([body_fact | rest_body], known_facts, substitutions) do
    # For each current substitution, try to match body_fact with known facts
    new_substitutions =
      Enum.flat_map(substitutions, fn subst ->
        # Apply current substitution to body fact
        instantiated_body = Unifier.apply_substitution(body_fact, subst)

        # Try to unify with each known fact
        Enum.flat_map(known_facts, fn known_fact ->
          case Unifier.unify(instantiated_body, known_fact) do
            {:ok, new_bindings} ->
              # Merge substitutions
              merged = Map.merge(subst, new_bindings)
              [merged]

            {:error, :unification_failed} ->
              []
          end
        end)
      end)
      |> Enum.uniq()

    if new_substitutions == [] do
      # No valid substitutions found, rule cannot be applied
      []
    else
      # Continue with remaining body facts
      find_substitutions_recursive(rest_body, known_facts, new_substitutions)
    end
  end
end
