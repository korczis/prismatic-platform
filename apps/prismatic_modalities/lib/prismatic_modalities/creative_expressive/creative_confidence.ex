defmodule PrismaticModalities.CreativeExpressive.CreativeConfidence do
  @moduledoc """
  Creative Confidence Modality

  Artistic ability belief and expression

  Category: creative_expressive
  Driving Traits: self_efficacy, confidence, expression
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Creative Confidence"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Artistic ability belief and expression"
  end

  @impl true
  def driving_traits do
    [:self_efficacy, :confidence, :expression]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CreativeExpressive.CreativeConfidence.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CreativeExpressive.CreativeConfidence.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CreativeExpressive.CreativeConfidence.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
