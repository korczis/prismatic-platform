defmodule PrismaticModalities.TaskAchievement.MasteryPursuitDisplay do
  @moduledoc """
  Mastery Pursuit Display Modality

  Skill development focus and dedication

  Category: task_achievement
  Driving Traits: growth_orientation, persistence, curiosity
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Mastery Pursuit Display"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Skill development focus and dedication"
  end

  @impl true
  def driving_traits do
    [:growth_orientation, :persistence, :curiosity]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.MasteryPursuitDisplay.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.MasteryPursuitDisplay.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.MasteryPursuitDisplay.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
