defmodule PrismaticModalities.TaskAchievement.DeadlineResponseStyle do
  @moduledoc """
  Deadline Response Style Modality

  Time pressure reaction and management

  Category: task_achievement
  Driving Traits: stress_tolerance, time_management, conscientiousness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Deadline Response Style"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Time pressure reaction and management"
  end

  @impl true
  def driving_traits do
    [:stress_tolerance, :time_management, :conscientiousness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.DeadlineResponseStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.DeadlineResponseStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.DeadlineResponseStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
