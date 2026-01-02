defmodule PrismaticModalities.CognitiveExpression.DecisionSpeed do
  @moduledoc """
  Decision Speed Modality

  Choice-making timeline and deliberation

  Category: cognitive_expression
  Driving Traits: decisiveness, confidence, risk_tolerance
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Decision Speed"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Choice-making timeline and deliberation"
  end

  @impl true
  def driving_traits do
    [:decisiveness, :confidence, :risk_tolerance]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CognitiveExpression.DecisionSpeed.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CognitiveExpression.DecisionSpeed.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CognitiveExpression.DecisionSpeed.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
