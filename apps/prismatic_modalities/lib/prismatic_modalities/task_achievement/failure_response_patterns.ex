defmodule PrismaticModalities.TaskAchievement.FailureResponsePatterns do
  @moduledoc """
  Failure Response Patterns Modality

  Setback handling and recovery approach

  Category: task_achievement
  Driving Traits: resilience, growth_mindset, self_compassion
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Failure Response Patterns"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Setback handling and recovery approach"
  end

  @impl true
  def driving_traits do
    [:resilience, :growth_mindset, :self_compassion]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
