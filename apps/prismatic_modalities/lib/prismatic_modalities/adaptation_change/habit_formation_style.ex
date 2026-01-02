defmodule PrismaticModalities.AdaptationChange.HabitFormationStyle do
  @moduledoc """
  Habit Formation Style Modality

  Routine establishment and maintenance

  Category: adaptation_change
  Driving Traits: consistency, discipline, structure
  """

  use PrismaticModalities.ModalityBehaviour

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
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.HabitFormationStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.HabitFormationStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.HabitFormationStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
