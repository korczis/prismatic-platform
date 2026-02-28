defmodule PrismaticModalities.TaskAchievement.TaskOrganizationStyle do
  @moduledoc """
  Task Organization Style Modality

  Work structuring and planning approach

  Category: task_achievement
  Driving Traits: organization, systematic_thinking, planning
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Task Organization Style"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Work structuring and planning approach"
  end

  @impl true
  def driving_traits do
    [:organization, :systematic_thinking, :planning]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
