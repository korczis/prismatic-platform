defmodule PrismaticModalities.EmotionalExpression.JoyExpressionIntensity do
  @moduledoc """
  Joy Expression Intensity Modality

  Happiness manifestation magnitude

  Category: emotional_expression
  Driving Traits: positivity, emotional_expression, openness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Joy Expression Intensity"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Happiness manifestation magnitude"
  end

  @impl true
  def driving_traits do
    [:positivity, :emotional_expression, :openness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.EmotionalExpression.JoyExpressionIntensity.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.EmotionalExpression.JoyExpressionIntensity.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.EmotionalExpression.JoyExpressionIntensity.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
