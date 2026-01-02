defmodule PrismaticModalities.NonverbalCommunication.SubmissionIndicators do
  @moduledoc """
  Submission Indicators Modality

  Deference and yielding body language

  Category: nonverbal_communication
  Driving Traits: agreeableness, conflict_avoidance, humility
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Submission Indicators"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Deference and yielding body language"
  end

  @impl true
  def driving_traits do
    [:agreeableness, :conflict_avoidance, :humility]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.SubmissionIndicators.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.SubmissionIndicators.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.SubmissionIndicators.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
