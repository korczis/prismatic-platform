defmodule PrismaticModalities.TaskAchievement.StatusAwarenessExpression do
  @moduledoc """
  Status Awareness Expression Modality

  Hierarchy consciousness and navigation

  Category: task_achievement
  Driving Traits: status_awareness, ambition, social_intelligence
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Status Awareness Expression"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Hierarchy consciousness and navigation"
  end

  @impl true
  def driving_traits do
    [:status_awareness, :ambition, :social_intelligence]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.StatusAwarenessExpression.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.StatusAwarenessExpression.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.StatusAwarenessExpression.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
