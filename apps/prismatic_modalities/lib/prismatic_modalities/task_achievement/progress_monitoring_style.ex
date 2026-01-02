defmodule PrismaticModalities.TaskAchievement.ProgressMonitoringStyle do
  @moduledoc """
  Progress Monitoring Style Modality

  Advancement tracking and evaluation

  Category: task_achievement
  Driving Traits: conscientiousness, attention_to_detail, goal_orientation
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Progress Monitoring Style"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Advancement tracking and evaluation"
  end

  @impl true
  def driving_traits do
    [:conscientiousness, :attention_to_detail, :goal_orientation]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.ProgressMonitoringStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.ProgressMonitoringStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.ProgressMonitoringStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
