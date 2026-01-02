defmodule PrismaticModalities.TaskAchievement.PerfectionismExpression do
  @moduledoc """
  Perfectionism Expression Modality

  Flawlessness pursuit and satisfaction threshold

  Category: task_achievement
  Driving Traits: perfectionism, self_criticism, standards
  """

  use PrismaticModalities.ModalityBehaviour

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
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.PerfectionismExpression.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.PerfectionismExpression.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.PerfectionismExpression.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
