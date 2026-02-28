defmodule PrismaticModalities.TaskAchievement.EffortAllocationPatterns do
  @moduledoc """
  Effort Allocation Patterns Modality

  Energy and resource distribution

  Category: task_achievement
  Driving Traits: strategic_thinking, prioritization, efficiency
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Effort Allocation Patterns"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Energy and resource distribution"
  end

  @impl true
  def driving_traits do
    [:strategic_thinking, :prioritization, :efficiency]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
