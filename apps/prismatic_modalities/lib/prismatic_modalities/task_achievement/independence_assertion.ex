defmodule PrismaticModalities.TaskAchievement.IndependenceAssertion do
  @moduledoc """
  Independence Assertion Modality

  Autonomous work preference display

  Category: task_achievement
  Driving Traits: independence, self_reliance, initiative
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Independence Assertion"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Autonomous work preference display"
  end

  @impl true
  def driving_traits do
    [:independence, :self_reliance, :initiative]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
