defmodule PrismaticModalities.StressCoping.StressRecoveryPatterns do
  @moduledoc """
  Stress Recovery Patterns Modality

  Restoration and recuperation approach

  Category: stress_coping
  Driving Traits: resilience, self_care, adaptability
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Stress Recovery Patterns"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Restoration and recuperation approach"
  end

  @impl true
  def driving_traits do
    [:resilience, :self_care, :adaptability]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
