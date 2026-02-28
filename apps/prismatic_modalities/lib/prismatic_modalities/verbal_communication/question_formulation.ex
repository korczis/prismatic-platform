defmodule PrismaticModalities.VerbalCommunication.QuestionFormulation do
  @moduledoc """
  Question Formulation Modality

  Inquiry style and information seeking

  Category: verbal_communication
  Driving Traits: curiosity, analytical_thinking, communication_skills
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Question Formulation"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Inquiry style and information seeking"
  end

  @impl true
  def driving_traits do
    [:curiosity, :analytical_thinking, :communication_skills]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
