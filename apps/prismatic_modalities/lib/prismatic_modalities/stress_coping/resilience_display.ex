defmodule PrismaticModalities.StressCoping.ResilienceDisplay do
  @moduledoc """
  Resilience Display Modality

  Bouncing back demonstration and narrative

  Category: stress_coping
  Driving Traits: resilience, optimism, strength
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Resilience Display"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Bouncing back demonstration and narrative"
  end

  @impl true
  def driving_traits do
    [:resilience, :optimism, :strength]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
