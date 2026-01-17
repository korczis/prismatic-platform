defmodule PrismaticModalities.NonverbalCommunication.SubmissionIndicators do
  @moduledoc """
  Submission Indicators Modality

  Deference and yielding body language

  Category: nonverbal_communication
  Driving Traits: agreeableness, conflict_avoidance, humility
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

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
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
