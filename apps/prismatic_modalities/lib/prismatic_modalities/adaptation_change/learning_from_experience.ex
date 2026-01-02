defmodule PrismaticModalities.AdaptationChange.LearningFromExperience do
  @moduledoc """
  Learning From Experience Modality

  Past event integration and application

  Category: adaptation_change
  Driving Traits: reflection, wisdom, growth
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Learning From Experience"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Past event integration and application"
  end

  @impl true
  def driving_traits do
    [:reflection, :wisdom, :growth]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.LearningFromExperience.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.LearningFromExperience.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.LearningFromExperience.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
