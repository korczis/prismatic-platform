defmodule PrismaticModalities.LearningKnowledge.WisdomExpression do
  @moduledoc """
  Wisdom Expression Modality

  Deep insight and understanding manifestation

  Category: learning_knowledge
  Driving Traits: wisdom, experience, perspective
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Wisdom Expression"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Deep insight and understanding manifestation"
  end

  @impl true
  def driving_traits do
    [:wisdom, :experience, :perspective]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.LearningKnowledge.WisdomExpression.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.LearningKnowledge.WisdomExpression.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.LearningKnowledge.WisdomExpression.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
