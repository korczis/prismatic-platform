defmodule PrismaticModalities.TaskAchievement.PerfectionismExpression do
  @moduledoc """
  Perfectionism Expression Modality

  Flawlessness pursuit and satisfaction threshold

  Category: task_achievement
  Driving Traits: perfectionism, self_criticism, standards
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Perfectionism Expression"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Flawlessness pursuit and satisfaction threshold"
  end

  @impl true
  def driving_traits do
    [:perfectionism, :self_criticism, :standards]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
