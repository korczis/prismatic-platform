defmodule PrismaticModalities.StressCoping.SelfCarePrioritization do
  @moduledoc """
  Self Care Prioritization Modality

  Well-being maintenance behavior

  Category: stress_coping
  Driving Traits: self_awareness, self_compassion, balance
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Self Care Prioritization"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Well-being maintenance behavior"
  end

  @impl true
  def driving_traits do
    [:self_awareness, :self_compassion, :balance]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.SelfCarePrioritization.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.SelfCarePrioritization.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.SelfCarePrioritization.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
