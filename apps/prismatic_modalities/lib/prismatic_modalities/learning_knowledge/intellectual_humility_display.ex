defmodule PrismaticModalities.LearningKnowledge.IntellectualHumilityDisplay do
  @moduledoc """
  Intellectual Humility Display Modality

  Knowledge limitation acknowledgment

  Category: learning_knowledge
  Driving Traits: humility, self_awareness, openness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Intellectual Humility Display"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Knowledge limitation acknowledgment"
  end

  @impl true
  def driving_traits do
    [:humility, :self_awareness, :openness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.LearningKnowledge.IntellectualHumilityDisplay.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.LearningKnowledge.IntellectualHumilityDisplay.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.LearningKnowledge.IntellectualHumilityDisplay.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
