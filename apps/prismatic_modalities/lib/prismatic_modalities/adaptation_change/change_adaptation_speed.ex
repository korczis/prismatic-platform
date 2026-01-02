defmodule PrismaticModalities.AdaptationChange.ChangeAdaptationSpeed do
  @moduledoc """
  Change Adaptation Speed Modality

  Modification adjustment timeline

  Category: adaptation_change
  Driving Traits: adaptability, flexibility, openness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Change Adaptation Speed"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Modification adjustment timeline"
  end

  @impl true
  def driving_traits do
    [:adaptability, :flexibility, :openness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.ChangeAdaptationSpeed.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.ChangeAdaptationSpeed.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.ChangeAdaptationSpeed.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
