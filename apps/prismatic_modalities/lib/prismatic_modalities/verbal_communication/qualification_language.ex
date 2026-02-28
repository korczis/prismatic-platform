defmodule PrismaticModalities.VerbalCommunication.QualificationLanguage do
  @moduledoc """
  Qualification Language Modality

  Hedge words and certainty modulation

  Category: verbal_communication
  Driving Traits: epistemic_humility, precision, caution
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Qualification Language"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Hedge words and certainty modulation"
  end

  @impl true
  def driving_traits do
    [:epistemic_humility, :precision, :caution]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
