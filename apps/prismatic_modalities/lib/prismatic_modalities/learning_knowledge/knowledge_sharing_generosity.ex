defmodule PrismaticModalities.LearningKnowledge.KnowledgeSharingGenerosity do
  @moduledoc """
  Knowledge Sharing Generosity Modality

  Information provision willingness

  Category: learning_knowledge
  Driving Traits: generosity, helpfulness, collaboration
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Knowledge Sharing Generosity"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Information provision willingness"
  end

  @impl true
  def driving_traits do
    [:generosity, :helpfulness, :collaboration]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.LearningKnowledge.KnowledgeSharingGenerosity.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.LearningKnowledge.KnowledgeSharingGenerosity.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.LearningKnowledge.KnowledgeSharingGenerosity.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
