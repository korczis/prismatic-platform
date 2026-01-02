defmodule PrismaticModalities.TaskAchievement.CollaborationApproach do
  @moduledoc """
  Collaboration Approach Modality

  Teamwork style and cooperation patterns

  Category: task_achievement
  Driving Traits: collaboration, openness, communication
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Collaboration Approach"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Teamwork style and cooperation patterns"
  end

  @impl true
  def driving_traits do
    [:collaboration, :openness, :communication]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.CollaborationApproach.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.CollaborationApproach.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.CollaborationApproach.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
