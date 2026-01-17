defmodule PrismaticModalities.AdaptationChange.FeedbackIntegration do
  @moduledoc """
  Feedback Integration Modality

  Correction incorporation and adjustment

  Category: adaptation_change
  Driving Traits: openness, growth_mindset, humility
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Feedback Integration"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Correction incorporation and adjustment"
  end

  @impl true
  def driving_traits do
    [:openness, :growth_mindset, :humility]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
