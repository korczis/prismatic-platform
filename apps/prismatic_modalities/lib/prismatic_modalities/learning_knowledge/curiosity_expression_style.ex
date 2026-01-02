defmodule PrismaticModalities.LearningKnowledge.CuriosityExpressionStyle do
  @moduledoc """
  Curiosity Expression Style Modality

  Interest and exploration manifestation

  Category: learning_knowledge
  Driving Traits: curiosity, openness, enthusiasm
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Curiosity Expression Style"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Interest and exploration manifestation"
  end

  @impl true
  def driving_traits do
    [:curiosity, :openness, :enthusiasm]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.LearningKnowledge.CuriosityExpressionStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.LearningKnowledge.CuriosityExpressionStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.LearningKnowledge.CuriosityExpressionStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
