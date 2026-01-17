defmodule PrismaticModalities.VerbalCommunication.SentenceStructure do
  @moduledoc """
  Sentence Structure Modality

  Grammar complexity and syntactic patterns

  Category: verbal_communication
  Driving Traits: systematic_thinking, verbal_fluency, attention_to_detail
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Sentence Structure"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Grammar complexity and syntactic patterns"
  end

  @impl true
  def driving_traits do
    [:systematic_thinking, :verbal_fluency, :attention_to_detail]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
