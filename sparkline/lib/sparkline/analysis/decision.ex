defmodule Sparkline.Analysis.Decision do
  @moduledoc """
  Canonical decision mapper for normalizing and handling analysis decision values.

  This module provides a single source of truth for decision values, ensuring
  consistency across the API, storage, and UI layers.

  ## Canonical Values (JWT Golden Contract)

  The system recognizes three canonical decision values per JWT contract:
  - `"post"` - Content recommended for posting
  - `"revise_content"` - Content needs revision before posting
  - `"do_not_post"` - Content not recommended for posting

  ## Input Normalization

  The module handles various input formats including:
  - Canonical values (passthrough)
  - Legacy values ("strong_post", "weak_post")
  - Engagement confidence values ("safe_to_post", "safe_but_weak_signal", "high_engagement_potential")
  - Human-readable labels ("Post", "Revise content", "Do not post")
  """

  @type canonical_decision :: String.t()
  @type decision_input :: String.t() | nil

  # JWT Golden Contract canonical decision values
  @decision_post "post"
  @decision_revise "revise_content"
  @decision_do_not_post "do_not_post"

  @canonical_decisions [@decision_post, @decision_revise, @decision_do_not_post]

  # Engagement confidence values (for mapping)
  @engagement_safe_to_post "safe_to_post"
  @engagement_safe_but_weak "safe_but_weak_signal"
  @engagement_high_engagement "high_engagement_potential"

  @doc """
  Normalizes various decision input formats to canonical enum values.

  ## Examples

      iex> Decision.normalize_decision("post")
      "post"

      iex> Decision.normalize_decision("revise_content")
      "revise_content"

      iex> Decision.normalize_decision("do_not_post")
      "do_not_post"

      iex> Decision.normalize_decision("strong_post")
      "post"

      iex> Decision.normalize_decision("weak_post")
      "revise_content"

      iex> Decision.normalize_decision("safe_to_post")
      "post"

      iex> Decision.normalize_decision("safe_but_weak_signal")
      "revise_content"

      iex> Decision.normalize_decision("high_engagement_potential")
      "post"

      iex> Decision.normalize_decision(nil)
      nil

      iex> Decision.normalize_decision("unknown")
      nil
  """
  @spec normalize_decision(decision_input()) :: canonical_decision() | nil
  def normalize_decision(nil), do: nil
  def normalize_decision(""), do: nil

  # Canonical values (passthrough)
  def normalize_decision(@decision_post), do: @decision_post
  def normalize_decision(@decision_revise), do: @decision_revise
  def normalize_decision(@decision_do_not_post), do: @decision_do_not_post

  # Engagement confidence mappings
  def normalize_decision(@engagement_safe_to_post), do: @decision_post
  def normalize_decision(@engagement_safe_but_weak), do: @decision_revise
  def normalize_decision(@engagement_high_engagement), do: @decision_post

  # Legacy format mappings (maintain backwards compatibility)
  def normalize_decision("strong_post"), do: @decision_post
  def normalize_decision("weak_post"), do: @decision_revise

  # Human-readable label mappings (case-insensitive)
  def normalize_decision(value) when is_binary(value) do
    case String.downcase(String.trim(value)) do
      # Canonical mappings
      "post" -> @decision_post
      "revise content" -> @decision_revise
      "revise_content" -> @decision_revise
      "do not post" -> @decision_do_not_post
      "do_not_post" -> @decision_do_not_post

      # Engagement confidence mappings (for backward compatibility)
      "safe to post" -> @decision_post
      "safe_to_post" -> @decision_post
      "safe but weak signal" -> @decision_revise
      "safe_but_weak_signal" -> @decision_revise
      "high engagement potential" -> @decision_post
      "high_engagement_potential" -> @decision_post

      _ -> nil
    end
  end

  def normalize_decision(_), do: nil

  @doc """
  Maps canonical decision values to human-readable labels for UI display.

  ## Examples

      iex> Decision.decision_label("post")
      "Post"

      iex> Decision.decision_label("revise_content")
      "Revise content"

      iex> Decision.decision_label("do_not_post")
      "Do not post"

      iex> Decision.decision_label(nil)
      "Unknown"

      iex> Decision.decision_label("invalid")
      "Unknown"
  """
  @spec decision_label(canonical_decision() | nil) :: String.t()
  def decision_label(@decision_post), do: "Post"
  def decision_label(@decision_revise), do: "Revise content"
  def decision_label(@decision_do_not_post), do: "Do not post"
  def decision_label(nil), do: "Unknown"
  def decision_label(_), do: "Unknown"

  @doc """
  Maps canonical decision values to CSS classes for UI styling.

  Returns appropriate Tailwind CSS classes for text color and weight
  based on the decision:
  - Post: Green text (positive)
  - Revise content: Yellow text (caution)
  - Do not post: Red text (negative)

  ## Examples

      iex> Decision.decision_class("post")
      "text-green-600 font-semibold"

      iex> Decision.decision_class("revise_content")
      "text-yellow-600 font-semibold"

      iex> Decision.decision_class("do_not_post")
      "text-red-600 font-semibold"

      iex> Decision.decision_class(nil)
      "text-gray-500"

      iex> Decision.decision_class("invalid")
      "text-gray-500"
  """
  @spec decision_class(canonical_decision() | nil) :: String.t()
  def decision_class(@decision_post), do: "text-green-600 font-semibold"
  def decision_class(@decision_revise), do: "text-yellow-600 font-semibold"
  def decision_class(@decision_do_not_post), do: "text-red-600 font-semibold"
  def decision_class(nil), do: "text-gray-500"
  def decision_class(_), do: "text-gray-500"

  @doc """
  Returns the list of canonical decision values.

  Useful for validations, schemas, and generating documentation.

  ## Examples

      iex> Decision.canonical_decisions()
      ["post", "revise_content", "do_not_post"]
  """
  @spec canonical_decisions() :: [canonical_decision()]
  def canonical_decisions, do: @canonical_decisions

  @doc """
  Validates if a value is a canonical decision.

  ## Examples

      iex> Decision.valid_decision?("post")
      true

      iex> Decision.valid_decision?("revise_content")
      true

      iex> Decision.valid_decision?("do_not_post")
      true

      iex> Decision.valid_decision?("safe_to_post")
      false

      iex> Decision.valid_decision?(nil)
      false
  """
  @spec valid_decision?(any()) :: boolean()
  def valid_decision?(value) when value in @canonical_decisions, do: true
  def valid_decision?(_), do: false

  @doc """
  Returns a severity score for a decision (higher is better/more positive).

  Useful for sorting or filtering decisions by positivity level.

  ## Examples

      iex> Decision.decision_severity("post")
      3

      iex> Decision.decision_severity("revise_content")
      2

      iex> Decision.decision_severity("do_not_post")
      1

      iex> Decision.decision_severity(nil)
      0
  """
  @spec decision_severity(canonical_decision() | nil) :: non_neg_integer()
  def decision_severity(@decision_post), do: 3
  def decision_severity(@decision_revise), do: 2
  def decision_severity(@decision_do_not_post), do: 1
  def decision_severity(_), do: 0
end
