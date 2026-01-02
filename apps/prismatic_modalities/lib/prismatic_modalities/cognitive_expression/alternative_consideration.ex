defmodule PrismaticModalities.CognitiveExpression.AlternativeConsideration do
  @moduledoc """
  Alternative Consideration Modality

  Multiple option exploration behavior

  Category: cognitive_expression
  Driving Traits: open_mindedness, analytical_thinking, thoroughness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Alternative Consideration"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Multiple option exploration behavior"
  end

  @impl true
  def driving_traits do
    [:open_mindedness, :analytical_thinking, :thoroughness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CognitiveExpression.AlternativeConsideration.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CognitiveExpression.AlternativeConsideration.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CognitiveExpression.AlternativeConsideration.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
