defmodule PrismaticModalities.StressCoping.ProblemFocusedCoping do
  @moduledoc """
  Problem Focused Coping Modality

  Direct issue resolution approach

  Category: stress_coping
  Driving Traits: problem_solving, action_orientation, pragmatism
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Problem Focused Coping"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Direct issue resolution approach"
  end

  @impl true
  def driving_traits do
    [:problem_solving, :action_orientation, :pragmatism]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.ProblemFocusedCoping.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.ProblemFocusedCoping.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.ProblemFocusedCoping.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
