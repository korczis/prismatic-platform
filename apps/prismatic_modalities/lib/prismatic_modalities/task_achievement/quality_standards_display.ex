defmodule PrismaticModalities.TaskAchievement.QualityStandardsDisplay do
  @moduledoc """
  Quality Standards Display Modality

  Excellence criteria and expectations

  Category: task_achievement
  Driving Traits: perfectionism, conscientiousness, standards
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Quality Standards Display"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Excellence criteria and expectations"
  end

  @impl true
  def driving_traits do
    [:perfectionism, :conscientiousness, :standards]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.QualityStandardsDisplay.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.QualityStandardsDisplay.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.QualityStandardsDisplay.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
