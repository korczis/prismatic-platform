defmodule PrismaticModalities.AdaptationChange.HabitFormationStyle do
  @moduledoc """
  Habit Formation Style Modality

  Routine establishment and maintenance

  Category: adaptation_change
  Driving Traits: consistency, discipline, structure
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Habit Formation Style"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Routine establishment and maintenance"
  end

  @impl true
  def driving_traits do
    [:consistency, :discipline, :structure]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
