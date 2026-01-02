defmodule PrismaticModalities.VerbalCommunication.RepetitionPatterns do
  @moduledoc """
  Repetition Patterns Modality

  Key point emphasis through restatement

  Category: verbal_communication
  Driving Traits: thoroughness, teaching_ability, patience
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Repetition Patterns"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Key point emphasis through restatement"
  end

  @impl true
  def driving_traits do
    [:thoroughness, :teaching_ability, :patience]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.RepetitionPatterns.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.RepetitionPatterns.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.RepetitionPatterns.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
