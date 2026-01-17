defmodule PrismaticModalities.LearningKnowledge.CreativeSynthesis do
  @moduledoc """
  Creative Synthesis Modality

  Novel combination and innovation generation

  Category: learning_knowledge
  Driving Traits: creativity, integration, originality
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Creative Synthesis"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Novel combination and innovation generation"
  end

  @impl true
  def driving_traits do
    [:creativity, :integration, :originality]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
