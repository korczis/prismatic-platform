defmodule PrismaticModalities.CreativeExpressive.CreativePersistence do
  @moduledoc """
  Creative Persistence Modality

  Artistic effort continuation despite obstacles

  Category: creative_expressive
  Driving Traits: persistence, dedication, resilience
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Creative Persistence"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Artistic effort continuation despite obstacles"
  end

  @impl true
  def driving_traits do
    [:persistence, :dedication, :resilience]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
