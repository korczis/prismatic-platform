defmodule PrismaticModalities.TaskAchievement.RecognitionSeeking do
  @moduledoc """
  Recognition Seeking Modality

  Acknowledgment and validation pursuit

  Category: task_achievement
  Driving Traits: need_for_recognition, self_esteem, social_motivation
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Recognition Seeking"

  @impl true
  def category, do: :task_achievement

  @impl true
  def description do
    "Acknowledgment and validation pursuit"
  end

  @impl true
  def driving_traits do
    [:need_for_recognition, :self_esteem, :social_motivation]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.TaskAchievement.RecognitionSeeking.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.TaskAchievement.RecognitionSeeking.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.TaskAchievement.RecognitionSeeking.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
