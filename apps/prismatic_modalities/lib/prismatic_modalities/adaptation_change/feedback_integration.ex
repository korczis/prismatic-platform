defmodule PrismaticModalities.AdaptationChange.FeedbackIntegration do
  @moduledoc """
  Feedback Integration Modality

  Correction incorporation and adjustment

  Category: adaptation_change
  Driving Traits: openness, growth_mindset, humility
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Feedback Integration"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Correction incorporation and adjustment"
  end

  @impl true
  def driving_traits do
    [:openness, :growth_mindset, :humility]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.FeedbackIntegration.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.FeedbackIntegration.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.FeedbackIntegration.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
