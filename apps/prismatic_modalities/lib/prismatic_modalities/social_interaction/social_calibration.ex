defmodule PrismaticModalities.SocialInteraction.SocialCalibration do
  @moduledoc """
  Social Calibration Modality

  Appropriateness sensing and adjustment

  Category: social_interaction
  Driving Traits: social_intelligence, adaptability, awareness
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Social Calibration"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Appropriateness sensing and adjustment"
  end

  @impl true
  def driving_traits do
    [:social_intelligence, :adaptability, :awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
