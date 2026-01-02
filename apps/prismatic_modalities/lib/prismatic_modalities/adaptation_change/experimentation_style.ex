defmodule PrismaticModalities.AdaptationChange.ExperimentationStyle do
  @moduledoc """
  Experimentation Style Modality

  New behavior trial and exploration

  Category: adaptation_change
  Driving Traits: curiosity, risk_tolerance, playfulness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Experimentation Style"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "New behavior trial and exploration"
  end

  @impl true
  def driving_traits do
    [:curiosity, :risk_tolerance, :playfulness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.ExperimentationStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.ExperimentationStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.ExperimentationStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
