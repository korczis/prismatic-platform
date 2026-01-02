defmodule PrismaticModalities.LearningKnowledge.LearningErrorTolerance do
  @moduledoc """
  Learning Error Tolerance Modality

  Mistake acceptance during acquisition

  Category: learning_knowledge
  Driving Traits: growth_mindset, resilience, self_compassion
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Learning Error Tolerance"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Mistake acceptance during acquisition"
  end

  @impl true
  def driving_traits do
    [:growth_mindset, :resilience, :self_compassion]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.LearningKnowledge.LearningErrorTolerance.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.LearningKnowledge.LearningErrorTolerance.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.LearningKnowledge.LearningErrorTolerance.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
