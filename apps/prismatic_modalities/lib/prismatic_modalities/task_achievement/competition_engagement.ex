defmodule PrismaticModalities.TaskAchievement.CompetitionEngagement do
  @moduledoc """
  Competition Engagement Modality

  Comparative performance participation

  Category: task_achievement
  Driving Traits: competitiveness, ambition, drive
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Competition Engagement"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Comparative performance participation"
  end

  @impl true
  def driving_traits do
    [:competitiveness, :ambition, :drive]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.CompetitionEngagement.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.CompetitionEngagement.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.CompetitionEngagement.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
