defmodule PrismaticIssueIntel.Telemetry do
  @moduledoc """
  Telemetry emission surface for the Issue Intelligence pipeline (Phase 5).

  ## 🇨🇿 Shrnutí

  Centrální modul pro emitování telemetrických událostí během životního
  cyklu issue artefaktu. Každý krok pipeline (vytvoření, skórování,
  validace, renderování) emituje strukturovanou událost, kterou mohou
  konzumovat dashboardy, observability nástroje (OTEL pilíř) a feedback
  smyčka pro samoučení.

  ## English (technical body)

  Emits structured `:telemetry` events for every stage of the
  `PrismaticIssueIntel.create/2` pipeline. Events conform to the standard
  three-part `:telemetry` shape — `event_name :: [atom()]`, `measurements
  :: map()`, `metadata :: map()`. No side effects beyond `:telemetry.execute/3`;
  handlers attach via `:telemetry.attach/4` (see `attach_default_logger/0`).

  ## Event surface

      [:prismatic_issue_intel, :issue, :created]
        measurements: %{count: 1, quality_score: integer() | nil}
        metadata: %{
          issue_id: String.t() | nil,
          pattern: atom() | nil,
          autonomous_execution: boolean() | nil,
          blast_radius_severity: atom() | nil,
          severity: PrismaticIssueIntel.Issue.severity_t(),
          issue_type: PrismaticIssueIntel.Issue.issue_type_t()
        }

      [:prismatic_issue_intel, :issue, :scored]
        measurements: %{score: 0..100, dim_scores: map()}
        metadata: %{
          issue_id: String.t() | nil,
          score_tier: :gold | :acceptable | :draft | :rejected
        }

      [:prismatic_issue_intel, :issue, :validated]
        measurements: %{passed: boolean()}
        metadata: %{
          issue_id: String.t() | nil,
          violations: [PrismaticIssueIntel.Validator.violation()],
          strict?: boolean()
        }

      [:prismatic_issue_intel, :issue, :rendered]
        measurements: %{render_duration_us: non_neg_integer(), output_size: non_neg_integer()}
        metadata: %{issue_id: String.t() | nil, renderer: :default}

  ## Usage from caller modules

  Caller modules use the convenience emitters (`emit_created/2`,
  `emit_scored/2`, `emit_validated/2`, `emit_rendered/2`) which avoid
  open-coding the event name list. This keeps event names canonical
  across the codebase (NMND — single source of truth).
  """

  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Issue.{BlastRadius, Pattern}

  @event_namespace [:prismatic_issue_intel, :issue]
  @event_created @event_namespace ++ [:created]
  @event_scored @event_namespace ++ [:scored]
  @event_validated @event_namespace ++ [:validated]
  @event_rendered @event_namespace ++ [:rendered]

  @typedoc "All canonical event names emitted by this module."
  @type event_name ::
          [:prismatic_issue_intel | :issue | :created | :scored | :validated | :rendered]

  @doc "Returns the canonical `created` event name."
  @spec event_created() :: event_name()
  def event_created, do: @event_created

  @doc "Returns the canonical `scored` event name."
  @spec event_scored() :: event_name()
  def event_scored, do: @event_scored

  @doc "Returns the canonical `validated` event name."
  @spec event_validated() :: event_name()
  def event_validated, do: @event_validated

  @doc "Returns the canonical `rendered` event name."
  @spec event_rendered() :: event_name()
  def event_rendered, do: @event_rendered

  @doc "Returns all four canonical event names (useful for handler attachment)."
  @spec all_events() :: [event_name()]
  def all_events, do: [@event_created, @event_scored, @event_validated, @event_rendered]

  @doc """
  Emit `:created` event for a successfully built issue.

  Measurements include the quality score when available; metadata captures
  routing-relevant attributes (pattern, severity, blast radius severity).
  """
  @spec emit_created(Issue.t(), keyword()) :: :ok
  def emit_created(%Issue{} = issue, opts \\ []) do
    measurements = %{
      count: 1,
      quality_score: extract_total_score(issue.quality_score)
    }

    metadata = %{
      issue_id: issue.id,
      pattern: extract_primary_pattern(issue.patterns),
      autonomous_execution: extract_autonomous_flag(issue.autonomous_execution),
      blast_radius_severity: extract_blast_radius_severity(issue.blast_radius),
      severity: issue.severity,
      issue_type: issue.issue_type
    }

    metadata = merge_extra_metadata(metadata, opts)

    :telemetry.execute(@event_created, measurements, metadata)
  end

  @doc """
  Emit `:scored` event after the Scorer assigns a quality score.

  `score_result` MUST be a `PrismaticIssueIntel.Scorer.result()` map.
  """
  @spec emit_scored(Issue.t(), map()) :: :ok
  def emit_scored(%Issue{} = issue, %{total: total, dimensions: dims, verdict: verdict})
      when is_integer(total) and is_map(dims) and is_atom(verdict) do
    measurements = %{score: total, dim_scores: dims}
    metadata = %{issue_id: issue.id, score_tier: verdict}

    :telemetry.execute(@event_scored, measurements, metadata)
  end

  @doc """
  Emit `:validated` event after the Validator runs.

  `violations` is the list returned by `PrismaticIssueIntel.Validator.violations/2`
  (may be empty). `passed?` is `true` when no `:error`-severity violations
  remain.
  """
  @spec emit_validated(Issue.t(), [map()], keyword()) :: :ok
  def emit_validated(%Issue{} = issue, violations, opts \\ []) when is_list(violations) do
    has_error? = Enum.any?(violations, fn v -> Map.get(v, :severity) == :error end)

    measurements = %{passed: not has_error?}

    metadata = %{
      issue_id: issue.id,
      violations: violations,
      strict?: Keyword.get(opts, :strict?, false)
    }

    :telemetry.execute(@event_validated, measurements, metadata)
  end

  @doc """
  Emit `:rendered` event after a renderer produces output.

  `duration_us` MUST be a non-negative integer (microseconds). `output`
  MUST be a binary; its `byte_size/1` is reported as `output_size`.
  """
  @spec emit_rendered(Issue.t(), non_neg_integer(), binary(), keyword()) :: :ok
  def emit_rendered(%Issue{} = issue, duration_us, output, opts \\ [])
      when is_integer(duration_us) and duration_us >= 0 and is_binary(output) do
    measurements = %{
      render_duration_us: duration_us,
      output_size: byte_size(output)
    }

    metadata = %{
      issue_id: issue.id,
      renderer: Keyword.get(opts, :renderer, :default)
    }

    :telemetry.execute(@event_rendered, measurements, metadata)
  end

  # ── Internal helpers (no telemetry side effects) ──────────────────

  @spec extract_total_score(map() | nil) :: integer() | nil
  defp extract_total_score(nil), do: nil
  defp extract_total_score(%{total: total}) when is_integer(total), do: total
  defp extract_total_score(_), do: nil

  @spec extract_primary_pattern([Pattern.t()] | nil) :: atom() | nil
  defp extract_primary_pattern(nil), do: nil
  defp extract_primary_pattern([]), do: nil
  defp extract_primary_pattern([%Pattern{primary: primary} | _]), do: primary
  defp extract_primary_pattern(_), do: nil

  @spec extract_autonomous_flag(map() | nil) :: boolean() | nil
  defp extract_autonomous_flag(nil), do: nil

  defp extract_autonomous_flag(%{safe_for_autonomous_implementation: flag})
       when is_boolean(flag),
       do: flag

  defp extract_autonomous_flag(_), do: nil

  @spec extract_blast_radius_severity(BlastRadius.t() | nil) :: atom() | nil
  defp extract_blast_radius_severity(nil), do: nil

  defp extract_blast_radius_severity(%BlastRadius{external_consumer_impact: impact}),
    do: impact

  defp extract_blast_radius_severity(_), do: nil

  @spec merge_extra_metadata(map(), keyword()) :: map()
  defp merge_extra_metadata(base, opts) do
    case Keyword.get(opts, :extra_metadata) do
      nil -> base
      extras when is_map(extras) -> Map.merge(base, extras)
    end
  end
end
