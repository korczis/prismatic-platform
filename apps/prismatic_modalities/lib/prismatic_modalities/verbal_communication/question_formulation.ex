defmodule PrismaticModalities.VerbalCommunication.QuestionFormulation do
  @moduledoc """
  Question Formulation Modality

  Inquiry style and information seeking

  Category: verbal_communication
  Driving Traits: curiosity, analytical_thinking, communication_skills
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Question Formulation"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Inquiry style and information seeking"
  end

  @impl true
  def driving_traits do
    [:curiosity, :analytical_thinking, :communication_skills]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.QuestionFormulation.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.QuestionFormulation.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.QuestionFormulation.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
