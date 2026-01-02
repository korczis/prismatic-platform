defmodule PrismaticModalities.TaskAchievement.SuccessCelebrationStyle do
  @moduledoc """
  Success Celebration Style Modality

  Achievement acknowledgment patterns

  Category: task_achievement
  Driving Traits: positivity, self_appreciation, social_sharing
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Success Celebration Style"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Achievement acknowledgment patterns"
  end

  @impl true
  def driving_traits do
    [:positivity, :self_appreciation, :social_sharing]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.SuccessCelebrationStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.SuccessCelebrationStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.SuccessCelebrationStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
