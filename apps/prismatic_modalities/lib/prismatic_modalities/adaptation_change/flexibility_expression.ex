defmodule PrismaticModalities.AdaptationChange.FlexibilityExpression do
  @moduledoc """
  Flexibility Expression Modality

  Behavioral adaptation demonstration

  Category: adaptation_change
  Driving Traits: flexibility, openness, resilience
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Flexibility Expression"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Behavioral adaptation demonstration"
  end

  @impl true
  def driving_traits do
    [:flexibility, :openness, :resilience]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
