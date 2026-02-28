defmodule PrismaticModalities.TaskAchievement.LegacyConcernDisplay do
  @moduledoc """
  Legacy Concern Display Modality

  Long-term impact consideration patterns

  Category: task_achievement
  Driving Traits: future_orientation, meaning_seeking, generativity
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Legacy Concern Display"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Long-term impact consideration patterns"
  end

  @impl true
  def driving_traits do
    [:future_orientation, :meaning_seeking, :generativity]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
