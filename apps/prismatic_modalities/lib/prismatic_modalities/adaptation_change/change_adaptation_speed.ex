defmodule PrismaticModalities.AdaptationChange.ChangeAdaptationSpeed do
  @moduledoc """
  Change Adaptation Speed Modality

  Modification adjustment timeline

  Category: adaptation_change
  Driving Traits: adaptability, flexibility, openness
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Change Adaptation Speed"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Modification adjustment timeline"
  end

  @impl true
  def driving_traits do
    [:adaptability, :flexibility, :openness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
