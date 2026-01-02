defmodule PrismaticModalities.AdaptationChange.HabitBreakingApproach do
  @moduledoc """
  Habit Breaking Approach Modality

  Pattern disruption and change method

  Category: adaptation_change
  Driving Traits: flexibility, willpower, self_awareness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Habit Breaking Approach"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Pattern disruption and change method"
  end

  @impl true
  def driving_traits do
    [:flexibility, :willpower, :self_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.HabitBreakingApproach.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.HabitBreakingApproach.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.HabitBreakingApproach.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
