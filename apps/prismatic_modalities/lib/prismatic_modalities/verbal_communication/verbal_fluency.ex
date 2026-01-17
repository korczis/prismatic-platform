defmodule PrismaticModalities.VerbalCommunication.VerbalFluency do
  @moduledoc """
  Verbal Fluency Modality

  Smooth speech production without hesitation

  Category: verbal_communication
  Driving Traits: confidence, verbal_ability, preparation
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Verbal Fluency"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Smooth speech production without hesitation"
  end

  @impl true
  def driving_traits do
    [:confidence, :verbal_ability, :preparation]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
