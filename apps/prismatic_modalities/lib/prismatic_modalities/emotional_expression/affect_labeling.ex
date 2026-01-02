defmodule PrismaticModalities.EmotionalExpression.AffectLabeling do
  @moduledoc """
  Affect Labeling Modality

  Emotion identification and articulation

  Category: emotional_expression
  Driving Traits: emotional_intelligence, self_awareness, verbal_ability
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Affect Labeling"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Emotion identification and articulation"
  end

  @impl true
  def driving_traits do
    [:emotional_intelligence, :self_awareness, :verbal_ability]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.EmotionalExpression.AffectLabeling.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.EmotionalExpression.AffectLabeling.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.EmotionalExpression.AffectLabeling.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
