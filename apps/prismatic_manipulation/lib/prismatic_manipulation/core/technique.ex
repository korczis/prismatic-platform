defmodule PrismaticManipulation.Core.Technique do
  @moduledoc """
  Core manipulation technique representation.

  A technique represents a specific manipulation method with:
  - Classification in the taxonomy
  - Detection signatures
  - Associated patterns
  - Countermeasures

  ## Structure

  Each technique belongs to a category and subcategory:

      %Technique{
        id: "cognitive.anchoring",
        name: "Anchoring Bias",
        category: :cognitive,
        subcategory: :anchoring,
        description: "Exploits tendency to rely on first piece of information",
        severity: :medium,
        indicators: [...],
        signatures: [...],
        countermeasures: [...]
      }

  ## Usage

      # Check if content matches technique
      case Technique.matches?(technique, content) do
        {:match, confidence, evidence} ->
          # Handle match
        :no_match ->
          # No manipulation detected
      end

  """

  alias PrismaticManipulation.Core.{Countermeasure, Indicator, Signature}

  @type category :: :cognitive | :emotional | :social | :informational | :technical

  @type severity :: :low | :medium | :high | :critical

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          category: category(),
          subcategory: atom(),
          description: String.t(),
          severity: severity(),
          indicators: [Indicator.t()],
          signatures: [Signature.t()],
          countermeasures: [Countermeasure.t()],
          variant_authorization: [:white | :gray | :black],
          metadata: map()
        }

  @enforce_keys [:id, :name, :category, :subcategory, :description, :severity]

  defstruct [
    :id,
    :name,
    :category,
    :subcategory,
    :description,
    :severity,
    indicators: [],
    signatures: [],
    countermeasures: [],
    variant_authorization: [:white, :gray, :black],
    metadata: %{}
  ]

  @doc """
  Create a new technique.

  ## Examples

      technique = Technique.new(
        id: "emotional.fear",
        name: "Fear-Based Manipulation",
        category: :emotional,
        subcategory: :fear,
        description: "Uses fear to influence decisions",
        severity: :high
      )

  """
  @spec new(keyword()) :: t()
  def new(attrs) do
    struct!(__MODULE__, attrs)
  end

  @doc """
  Check if content matches this technique.

  Returns match information if the technique's signatures and indicators
  match the content above the confidence threshold.

  ## Options

  - `:min_confidence` - Minimum confidence for match (default: 0.5)
  - `:include_evidence` - Include detailed evidence (default: true)

  ## Examples

      case Technique.matches?(technique, content) do
        {:match, 0.85, evidence} ->
          IO.puts("High confidence match")
        :no_match ->
          IO.puts("No manipulation detected")
      end

  """
  @spec matches?(t(), content :: term(), opts :: keyword()) ::
          {:match, confidence :: float(), evidence :: map()} | :no_match
  def matches?(%__MODULE__{} = technique, content, opts \\ []) do
    min_confidence = Keyword.get(opts, :min_confidence, 0.5)

    # Check signatures
    signature_matches =
      technique.signatures
      |> Enum.map(&Signature.check(&1, content))
      |> Enum.filter(fn {matched, _} -> matched end)

    # Check indicators
    indicator_matches =
      technique.indicators
      |> Enum.map(&Indicator.check(&1, content))
      |> Enum.filter(fn {matched, _} -> matched end)

    # Calculate confidence
    confidence = calculate_confidence(signature_matches, indicator_matches, technique)

    if confidence >= min_confidence do
      evidence = build_evidence(signature_matches, indicator_matches)
      {:match, confidence, evidence}
    else
      :no_match
    end
  end

  @doc """
  Check if technique is authorized for a variant.

  ## Examples

      Technique.authorized_for?(technique, :white)
      # => true

  """
  @spec authorized_for?(t(), variant :: atom()) :: boolean()
  def authorized_for?(%__MODULE__{variant_authorization: auth}, variant) do
    variant in auth
  end

  @doc """
  Get countermeasures for this technique.
  """
  @spec countermeasures(t()) :: [Countermeasure.t()]
  def countermeasures(%__MODULE__{countermeasures: cms}), do: cms

  # Private functions

  defp calculate_confidence(signature_matches, indicator_matches, technique) do
    total_signatures = length(technique.signatures)
    total_indicators = length(technique.indicators)
    matched_signatures = length(signature_matches)
    matched_indicators = length(indicator_matches)

    if total_signatures + total_indicators == 0 do
      0.0
    else
      # Weight signatures more heavily than indicators
      signature_weight = 0.7
      indicator_weight = 0.3

      signature_score =
        if total_signatures > 0,
          do: matched_signatures / total_signatures,
          else: 0.0

      indicator_score =
        if total_indicators > 0,
          do: matched_indicators / total_indicators,
          else: 0.0

      # Also factor in match strengths
      signature_strength =
        if matched_signatures > 0 do
          signature_matches
          |> Enum.map(fn {_, strength} -> strength end)
          |> Enum.sum()
          |> Kernel./(matched_signatures)
        else
          0.0
        end

      indicator_strength =
        if matched_indicators > 0 do
          indicator_matches
          |> Enum.map(fn {_, strength} -> strength end)
          |> Enum.sum()
          |> Kernel./(matched_indicators)
        else
          0.0
        end

      base_confidence =
        signature_score * signature_weight + indicator_score * indicator_weight

      strength_factor =
        if matched_signatures + matched_indicators > 0 do
          (signature_strength * matched_signatures + indicator_strength * matched_indicators) /
            (matched_signatures + matched_indicators)
        else
          0.0
        end

      # Combine base confidence with strength factor
      (base_confidence * 0.6 + strength_factor * 0.4)
      |> min(1.0)
      |> max(0.0)
    end
  end

  defp build_evidence(signature_matches, indicator_matches) do
    %{
      signatures: Enum.map(signature_matches, fn {_, data} -> data end),
      indicators: Enum.map(indicator_matches, fn {_, data} -> data end),
      signature_count: length(signature_matches),
      indicator_count: length(indicator_matches),
      timestamp: DateTime.utc_now()
    }
  end
end
