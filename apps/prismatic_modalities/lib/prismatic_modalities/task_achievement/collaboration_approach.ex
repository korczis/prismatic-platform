defmodule PrismaticModalities.TaskAchievement.CollaborationApproach do
  @moduledoc """
  Collaboration Approach Modality

  Teamwork style and cooperation patterns

  Category: task_achievement
  Driving Traits: collaboration, openness, communication
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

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
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
