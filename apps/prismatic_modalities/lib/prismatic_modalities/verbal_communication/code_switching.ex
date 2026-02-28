defmodule PrismaticModalities.VerbalCommunication.CodeSwitching do
  @moduledoc """
  Code Switching Modality

  Language register changes within conversation

  Category: verbal_communication
  Driving Traits: adaptability, social_awareness, verbal_fluency
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Code Switching"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Language register changes within conversation"
  end

  @impl true
  def driving_traits do
    [:adaptability, :social_awareness, :verbal_fluency]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
