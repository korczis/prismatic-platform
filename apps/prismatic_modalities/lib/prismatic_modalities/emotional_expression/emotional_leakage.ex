defmodule PrismaticModalities.EmotionalExpression.EmotionalLeakage do
  @moduledoc """
  Emotional Leakage Modality

  Unintended feeling spillover manifestation

  Category: emotional_expression
  Driving Traits: emotional_control, self_awareness, stress_level
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Emotional Leakage"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Unintended feeling spillover manifestation"
  end

  @impl true
  def driving_traits do
    [:emotional_control, :self_awareness, :stress_level]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.EmotionalExpression.EmotionalLeakage.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.EmotionalExpression.EmotionalLeakage.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.EmotionalExpression.EmotionalLeakage.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
