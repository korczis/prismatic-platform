defmodule PrismaticModalities.VerbalCommunication.QualificationLanguage do
  @moduledoc """
  Qualification Language Modality

  Hedge words and certainty modulation

  Category: verbal_communication
  Driving Traits: epistemic_humility, precision, caution
  """

  use PrismaticModalities.ModalityBehaviour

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
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.QualificationLanguage.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.QualificationLanguage.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.QualificationLanguage.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
