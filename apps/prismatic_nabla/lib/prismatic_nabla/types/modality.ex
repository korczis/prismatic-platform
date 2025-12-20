defmodule PrismaticNabla.Types.Modality do
  @moduledoc """
  Modality type definitions for sensory input classification.

  Represents the different types of sensory modalities that can be
  processed by the raw perception layer.
  """

  @type t :: :visual | :textual | :auditory | :structured | :temporal | :unknown

  @modalities [:visual, :textual, :auditory, :structured, :temporal, :unknown]

  @doc """
  Returns all valid modality types.
  """
  @spec all() :: [t()]
  def all, do: @modalities

  @doc """
  Checks if a given value is a valid modality.
  """
  @spec valid?(term()) :: boolean()
  def valid?(modality) when modality in @modalities, do: true
  def valid?(_), do: false

  @doc """
  Returns the default modality for unknown input types.
  """
  @spec default() :: t()
  def default, do: :unknown

  @modality_weights %{
    visual: 1.0,
    textual: 0.9,
    auditory: 0.8,
    structured: 0.85,
    temporal: 0.7,
    unknown: 0.5
  }

  @doc """
  Returns the weight for a given modality.
  """
  @spec weight(t()) :: float()
  def weight(modality), do: Map.get(@modality_weights, modality, 0.5)

  @doc """
  Calculates the combined weight for a list of modalities.
  Returns the average weight of all modalities in the list.
  """
  @spec combined_weight([t()]) :: float()
  def combined_weight([]), do: 0.5

  def combined_weight(modalities) when is_list(modalities) do
    total = Enum.reduce(modalities, 0.0, fn m, acc -> acc + weight(m) end)
    total / length(modalities)
  end
end
