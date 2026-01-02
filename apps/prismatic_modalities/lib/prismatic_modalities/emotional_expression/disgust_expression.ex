defmodule PrismaticModalities.EmotionalExpression.DisgustExpression do
  @moduledoc """
  Disgust Expression Modality

  Aversion and rejection manifestation

  Category: emotional_expression
  Driving Traits: sensitivity, moral_judgment, emotional_expression
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Disgust Expression"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Aversion and rejection manifestation"
  end

  @impl true
  def driving_traits do
    [:sensitivity, :moral_judgment, :emotional_expression]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.EmotionalExpression.DisgustExpression.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.EmotionalExpression.DisgustExpression.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.EmotionalExpression.DisgustExpression.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
