defmodule PrismaticModalities.EmotionalExpression.FearResponseVisibility do
  @moduledoc """
  Fear Response Visibility Modality

  Anxiety and threat reaction display

  Category: emotional_expression
  Driving Traits: anxiety, emotional_regulation, self_awareness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Fear Response Visibility"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Anxiety and threat reaction display"
  end

  @impl true
  def driving_traits do
    [:anxiety, :emotional_regulation, :self_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.EmotionalExpression.FearResponseVisibility.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.EmotionalExpression.FearResponseVisibility.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.EmotionalExpression.FearResponseVisibility.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
