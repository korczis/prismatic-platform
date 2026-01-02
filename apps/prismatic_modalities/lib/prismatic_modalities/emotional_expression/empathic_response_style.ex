defmodule PrismaticModalities.EmotionalExpression.EmpathicResponseStyle do
  @moduledoc """
  Empathic Response Style Modality

  Others emotion recognition and reaction

  Category: emotional_expression
  Driving Traits: empathy, compassion, social_intelligence
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Empathic Response Style"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Others emotion recognition and reaction"
  end

  @impl true
  def driving_traits do
    [:empathy, :compassion, :social_intelligence]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.EmotionalExpression.EmpathicResponseStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.EmotionalExpression.EmpathicResponseStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.EmotionalExpression.EmpathicResponseStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
