defmodule PrismaticModalities.CreativeExpressive.CreativeRiskTaking do
  @moduledoc """
  Creative Risk Taking Modality

  Experimental and unconventional choices

  Category: creative_expressive
  Driving Traits: risk_tolerance, creativity, courage
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Creative Risk Taking"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Experimental and unconventional choices"
  end

  @impl true
  def driving_traits do
    [:risk_tolerance, :creativity, :courage]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CreativeExpressive.CreativeRiskTaking.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CreativeExpressive.CreativeRiskTaking.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CreativeExpressive.CreativeRiskTaking.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
