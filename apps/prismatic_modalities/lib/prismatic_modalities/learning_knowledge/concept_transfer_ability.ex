defmodule PrismaticModalities.LearningKnowledge.ConceptTransferAbility do
  @moduledoc """
  Concept Transfer Ability Modality

  Cross-domain knowledge application

  Category: learning_knowledge
  Driving Traits: abstraction, flexibility, insight
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Concept Transfer Ability"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Cross-domain knowledge application"
  end

  @impl true
  def driving_traits do
    [:abstraction, :flexibility, :insight]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.LearningKnowledge.ConceptTransferAbility.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.LearningKnowledge.ConceptTransferAbility.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.LearningKnowledge.ConceptTransferAbility.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
