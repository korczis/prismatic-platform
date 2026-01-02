defmodule PrismaticModalities.VerbalCommunication.NarrativeConstruction do
  @moduledoc """
  Narrative Construction Modality

  Story-telling organization and flow

  Category: verbal_communication
  Driving Traits: creativity, communication_skills, sequential_thinking
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Narrative Construction"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Story-telling organization and flow"
  end

  @impl true
  def driving_traits do
    [:creativity, :communication_skills, :sequential_thinking]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.NarrativeConstruction.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.NarrativeConstruction.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.NarrativeConstruction.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
