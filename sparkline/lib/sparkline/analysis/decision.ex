defmodule Sparkline.Analysis.Decision do
  @moduledoc """
  Canonical decision mapper for normalizing and handling analysis decision values.

  This module provides a single source of truth for decision values, ensuring
  consistency across the API, storage, and UI layers.

  ## Canonical Values (Engagement Confidence Framework)

  The system recognizes three engagement confidence decision values:
  - `"safe_to_post"` - Content shows baseline or better engagement signals
  - `"safe_but_weak_signal"` - Content is safe to post but with weak engagement indicators
  - `"high_engagement_potential"` - Content shows strong engagement confidence signals

  ## Input Normalization

  The module handles various input formats including:
  - Legacy values ("strong_post", "weak_post")
  - Human-readable labels ("Post", "Revise content", "Do not post")
  - Canonical values (passthrough)
  """

  @type canonical_decision :: String.t()
  @type decision_input :: String.t() | nil

  # Engagement confidence decision values
  @decision_safe_to_post "safe_to_post"
  @decision_safe_but_weak "safe_but_weak_signal"
  @decision_high_engagement "high_engagement_potential"

  @canonical_decisions [@decision_safe_to_post, @decision_safe_but_weak, @decision_high_engagement]

  # Legacy support (backwards compatibility)
  @legacy_decision_post "post"
  @legacy_decision_revise "revise_content"
  @legacy_decision_do_not_post "do_not_post"

  @doc """
  Normalizes various decision input formats to canonical enum values.

  ## Examples

      iex> Decision.normalize_decision("strong_post")
      "high_engagement_potential"

      iex> Decision.normalize_decision("weak_post")
      "safe_but_weak_signal"

      iex> Decision.normalize_decision("post")
      "safe_to_post"

      iex> Decision.normalize_decision("SAFE_TO_POST")
      "safe_to_post"

      iex> Decision.normalize_decision("high_engagement_potential")
      "high_engagement_potential"

      iex> Decision.normalize_decision(nil)
      nil

      iex> Decision.normalize_decision("unknown")
      nil
  """
  @spec normalize_decision(decision_input()) :: canonical_decision() | nil
  def normalize_decision(nil), do: nil
  def normalize_decision(""), do: nil

  # Canonical values (passthrough)
  def normalize_decision(@decision_safe_to_post), do: @decision_safe_to_post
  def normalize_decision(@decision_safe_but_weak), do: @decision_safe_but_weak
  def normalize_decision(@decision_high_engagement), do: @decision_high_engagement

  # Legacy format mappings (maintain backwards compatibility)
  def normalize_decision("strong_post"), do: @decision_high_engagement
  def normalize_decision("weak_post"), do: @decision_safe_but_weak
  def normalize_decision(@legacy_decision_post), do: @decision_safe_to_post
  def normalize_decision(@legacy_decision_revise), do: @decision_safe_but_weak
  def normalize_decision(@legacy_decision_do_not_post), do: @decision_safe_but_weak  # Never reject baseline

  # Human-readable label mappings (case-insensitive)
  def normalize_decision(value) when is_binary(value) do
    case String.downcase(String.trim(value)) do
      "safe to post" -> @decision_safe_to_post
      "safe_to_post" -> @decision_safe_to_post
      "safe but weak signal" -> @decision_safe_but_weak
      "safe_but_weak_signal" -> @decision_safe_but_weak
      "high engagement potential" -> @decision_high_engagement
      "high_engagement_potential" -> @decision_high_engagement
      # Legacy mappings
      "post" -> @decision_safe_to_post
      "revise content" -> @decision_safe_but_weak
      "revise_content" -> @decision_safe_but_weak
      "do not post" -> @decision_safe_but_weak  # Never reject baseline
      "do_not_post" -> @decision_safe_but_weak  # Never reject baseline
      _ -> nil
    end
  end

  def normalize_decision(_), do: nil

  @doc """
  Maps canonical decision values to human-readable labels for UI display.

  ## Examples

      iex> Decision.decision_label("safe_to_post")
      "Safe to post"

      iex> Decision.decision_label("safe_but_weak_signal")
      "Safe but weak signal"

      iex> Decision.decision_label("high_engagement_potential")
      "High engagement potential"

      iex> Decision.decision_label(nil)
      "Unknown"

      iex> Decision.decision_label("invalid")
      "Unknown"
  """
  @spec decision_label(canonical_decision() | nil) :: String.t()
  def decision_label(@decision_safe_to_post), do: "Safe to post"
  def decision_label(@decision_safe_but_weak), do: "Safe but weak signal"
  def decision_label(@decision_high_engagement), do: "High engagement potential"
  # Legacy support
  def decision_label(@legacy_decision_post), do: "Safe to post"
  def decision_label(@legacy_decision_revise), do: "Safe but weak signal"
  def decision_label(@legacy_decision_do_not_post), do: "Safe but weak signal"
  def decision_label(nil), do: "Unknown"
  def decision_label(_), do: "Unknown"

  @doc """
  Maps canonical decision values to CSS classes for UI styling.

  Returns appropriate Tailwind CSS classes for text color and weight
  based on the engagement confidence level:
  - High engagement potential: Green text (strong signal)
  - Safe to post: Blue text (baseline confidence)
  - Safe but weak signal: Yellow text (caution, low confidence)

  ## Examples

      iex> Decision.decision_class("high_engagement_potential")
      "text-green-600 font-semibold"

      iex> Decision.decision_class("safe_to_post")
      "text-blue-600 font-semibold"

      iex> Decision.decision_class("safe_but_weak_signal")
      "text-yellow-600 font-semibold"

      iex> Decision.decision_class(nil)
      "text-gray-500"

      iex> Decision.decision_class("invalid")
      "text-gray-500"
  """
  @spec decision_class(canonical_decision() | nil) :: String.t()
  def decision_class(@decision_high_engagement), do: "text-green-600 font-semibold"
  def decision_class(@decision_safe_to_post), do: "text-blue-600 font-semibold"
  def decision_class(@decision_safe_but_weak), do: "text-yellow-600 font-semibold"
  # Legacy support
  def decision_class(@legacy_decision_post), do: "text-blue-600 font-semibold"
  def decision_class(@legacy_decision_revise), do: "text-yellow-600 font-semibold"
  def decision_class(@legacy_decision_do_not_post), do: "text-yellow-600 font-semibold"
  def decision_class(nil), do: "text-gray-500"
  def decision_class(_), do: "text-gray-500"

  @doc """
  Returns the list of canonical decision values.

  Useful for validations, schemas, and generating documentation.

  ## Examples

      iex> Decision.canonical_decisions()
      ["safe_to_post", "safe_but_weak_signal", "high_engagement_potential"]
  """
  @spec canonical_decisions() :: [canonical_decision()]
  def canonical_decisions, do: @canonical_decisions

  @doc """
  Validates if a value is a canonical decision.

  ## Examples

      iex> Decision.valid_decision?("safe_to_post")
      true

      iex> Decision.valid_decision?("high_engagement_potential")
      true

      iex> Decision.valid_decision?("post")
      false

      iex> Decision.valid_decision?(nil)
      false
  """
  @spec valid_decision?(any()) :: boolean()
  def valid_decision?(value) when value in @canonical_decisions, do: true
  def valid_decision?(_), do: false

  @doc """
  Returns a confidence score for an engagement decision (higher is more confident).

  Useful for sorting or filtering decisions by confidence level.

  ## Examples

      iex> Decision.decision_severity("high_engagement_potential")
      3

      iex> Decision.decision_severity("safe_to_post")
      2

      iex> Decision.decision_severity("safe_but_weak_signal")
      1

      iex> Decision.decision_severity(nil)
      0
  """
  @spec decision_severity(canonical_decision() | nil) :: non_neg_integer()
  def decision_severity(@decision_high_engagement), do: 3
  def decision_severity(@decision_safe_to_post), do: 2
  def decision_severity(@decision_safe_but_weak), do: 1
  # Legacy support
  def decision_severity(@legacy_decision_post), do: 2
  def decision_severity(@legacy_decision_revise), do: 1
  def decision_severity(@legacy_decision_do_not_post), do: 1
  def decision_severity(_), do: 0
end
