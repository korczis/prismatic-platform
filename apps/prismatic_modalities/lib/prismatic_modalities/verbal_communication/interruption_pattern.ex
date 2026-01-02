defmodule PrismaticModalities.VerbalCommunication.InterruptionPattern do
  @moduledoc """
  Interruption Pattern Modality

  Turn-taking behavior in conversations

  Category: verbal_communication
  Driving Traits: assertiveness, patience, social_awareness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Interruption Pattern"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Turn-taking behavior in conversations"
  end

  @impl true
  def driving_traits do
    [:assertiveness, :patience, :social_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.InterruptionPattern.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.InterruptionPattern.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.InterruptionPattern.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
