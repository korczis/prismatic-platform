defmodule Prismatic.Epistemic.ConflictDetector do
  @moduledoc """
  MVP conflict detection for epistemic pipeline.

  Not "solving truth" - just detecting conflicts, gaps, and inconsistencies.

  ## Conflict Types

  - **Value Conflict**: Same attribute, different values, different sources
  - **Format Conflict**: Same value, different formats (dedup candidates)
  - **Gap Detection**: Missing data where it "should" exist
  - **Temporal Conflict**: Data changed between fetches

  ## Example: First Reality Run (2025-12-14)

  Detected conflicts:
  - User assumed IČO 45274649 was "Česká spořitelna"
  - ARES returned "ČEZ, a. s."
  - This is exactly what the epistemic engine must catch!

  ## GitLab Tracking

  - EPIC: #119 Epistemic Pipeline B+A
  - Issue: #125 EP-006 Conflict Detection Engine MVP
  """

  alias Prismatic.Epistemic.{Assertion, SourceSpec}

  @type conflict_type :: :value | :format | :gap | :temporal | :identity_mismatch

  @type conflict :: %{
          id: String.t(),
          type: conflict_type(),
          subject: map(),
          attribute: atom() | nil,
          sources: [atom()],
          values: [term()],
          severity: :low | :medium | :high | :critical,
          detected_at: DateTime.t(),
          metadata: map()
        }

  @type gap :: %{
          entity: map(),
          expected_source: atom(),
          reason: atom(),
          impact: String.t()
        }

  @doc """
  Detect all conflicts in a set of assertions.
  """
  @spec detect_conflicts([Assertion.t()]) :: [conflict()]
  def detect_conflicts(assertions) do
    value_conflicts = detect_value_conflicts(assertions)
    format_conflicts = detect_format_conflicts(assertions)

    value_conflicts ++ format_conflicts
  end

  @doc """
  Detect value conflicts (same claim + subject, different values).
  """
  @spec detect_value_conflicts([Assertion.t()]) :: [conflict()]
  def detect_value_conflicts(assertions) do
    assertions
    |> Enum.group_by(fn a -> {a.claim, a.subject} end)
    |> Enum.flat_map(fn {{claim, subject}, grouped} ->
      unique_values = grouped |> Enum.map(& &1.value) |> Enum.uniq()

      if Enum.count(unique_values) > 1 do
        [
          %{
            id: generate_conflict_id(),
            type: :value,
            subject: subject,
            attribute: claim,
            sources: Enum.map(grouped, & &1.source_id) |> Enum.uniq(),
            values: unique_values,
            severity: calculate_severity(grouped),
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{
              assertion_ids: Enum.map(grouped, & &1.id),
              confidences: Enum.map(grouped, & &1.confidence)
            }
          }
        ]
      else
        []
      end
    end)
  end

  @doc """
  Detect format conflicts (same value, different representations).
  """
  @spec detect_format_conflicts([Assertion.t()]) :: [conflict()]
  def detect_format_conflicts(assertions) do
    # Group by subject and check for similar but not identical values
    assertions
    |> Enum.group_by(& &1.subject)
    |> Enum.flat_map(fn {subject, grouped} ->
      # Find values that are "similar" but not identical
      find_format_conflicts(subject, grouped)
    end)
  end

  @doc """
  Detect gaps (missing data where expected).
  """
  @spec detect_gaps(map(), [atom()], [Assertion.t()]) :: [gap()]
  def detect_gaps(entity, expected_sources, assertions) do
    actual_sources =
      assertions
      |> Enum.filter(fn a -> maps_equal?(a.subject, entity) end)
      |> Enum.map(& &1.source_id)
      |> Enum.uniq()

    missing_sources = expected_sources -- actual_sources

    Enum.map(missing_sources, fn source_id ->
      %{
        entity: entity,
        expected_source: source_id,
        reason: determine_gap_reason(source_id),
        impact: determine_gap_impact(source_id, entity)
      }
    end)
  end

  @doc """
  Create an identity mismatch conflict (user assumption vs reality).
  """
  @spec identity_mismatch(map(), term(), term(), atom()) :: conflict()
  def identity_mismatch(subject, assumed_value, actual_value, source_id) do
    %{
      id: generate_conflict_id(),
      type: :identity_mismatch,
      subject: subject,
      attribute: :identity,
      sources: [:user_input, source_id],
      values: [assumed_value, actual_value],
      severity: :high,
      detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        assumed_by: :user,
        verified_by: source_id,
        notes: "User assumption contradicted by authoritative source"
      }
    }
  end

  @doc """
  Summarize conflicts for reporting.
  """
  @spec summarize([conflict()]) :: map()
  def summarize(conflicts) do
    %{
      total: Enum.count(conflicts),
      by_type: Enum.frequencies_by(conflicts, & &1.type),
      by_severity: Enum.frequencies_by(conflicts, & &1.severity),
      critical_count: Enum.count(conflicts, &(&1.severity == :critical)),
      high_count: Enum.count(conflicts, &(&1.severity == :high))
    }
  end

  # Private functions

  defp generate_conflict_id do
    "conflict_#{System.unique_integer([:positive])}_#{:erlang.phash2(self())}"
  end

  defp calculate_severity(assertions) do
    max_confidence = assertions |> Enum.map(& &1.confidence) |> Enum.max()

    cond do
      max_confidence >= 0.9 -> :critical
      max_confidence >= 0.7 -> :high
      max_confidence >= 0.5 -> :medium
      true -> :low
    end
  end

  defp find_format_conflicts(subject, assertions) do
    # Simple implementation: look for string values that might be format variations
    string_values =
      assertions
      |> Enum.filter(fn a -> is_binary(a.value) end)
      |> Enum.group_by(& &1.claim)

    Enum.flat_map(string_values, fn {claim, same_claim_assertions} ->
      values = Enum.map(same_claim_assertions, & &1.value)

      if has_format_variations?(values) do
        [
          %{
            id: generate_conflict_id(),
            type: :format,
            subject: subject,
            attribute: claim,
            sources: Enum.map(same_claim_assertions, & &1.source_id) |> Enum.uniq(),
            values: values,
            severity: :low,
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{notes: "Possible format variations detected"}
          }
        ]
      else
        []
      end
    end)
  end

  defp has_format_variations?(values) do
    if Enum.count(values) < 2 do
      false
    else
      normalized = Enum.map(values, &normalize_for_comparison/1)
      # If normalized values are same but original values differ, it's a format conflict
      Enum.count(Enum.uniq(normalized)) < Enum.count(Enum.uniq(values))
    end
  end

  defp normalize_for_comparison(value) when is_binary(value) do
    value
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp normalize_for_comparison(value), do: value

  defp determine_gap_reason(source_id) do
    case SourceSpec.get(source_id) do
      nil -> :source_not_configured
      spec -> hd(spec.failure_modes ++ [:unknown])
    end
  end

  defp determine_gap_impact(source_id, _entity) do
    case source_id do
      :cz_or -> "Cannot verify statutory representatives"
      :cz_ares -> "Cannot verify company registration"
      :dns_resolver -> "Cannot resolve domain"
      :http_fetch -> "Cannot verify web presence"
      :github_public -> "Cannot verify code activity"
      _ -> "Missing data from source"
    end
  end

  defp maps_equal?(map1, map2) when is_map(map1) and is_map(map2) do
    Map.equal?(map1, map2)
  end

  defp maps_equal?(_, _), do: false
end
