defmodule PrismaticModalities.StressCoping.CopingStrategySelection do
  @moduledoc """
  Coping Strategy Selection Modality

  Pressure management approach choice

  Category: stress_coping
  Driving Traits: adaptability, self_awareness, resourcefulness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Coping Strategy Selection"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Pressure management approach choice"
  end

  @impl true
  def driving_traits do
    [:adaptability, :self_awareness, :resourcefulness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.CopingStrategySelection.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.CopingStrategySelection.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.CopingStrategySelection.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
