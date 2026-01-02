defmodule PrismaticModalities.TaskAchievement.CreditAttributionStyle do
  @moduledoc """
  Credit Attribution Style Modality

  Success and responsibility assignment

  Category: task_achievement
  Driving Traits: humility, fairness, self_awareness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Credit Attribution Style"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Success and responsibility assignment"
  end

  @impl true
  def driving_traits do
    [:humility, :fairness, :self_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.CreditAttributionStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.CreditAttributionStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.CreditAttributionStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
