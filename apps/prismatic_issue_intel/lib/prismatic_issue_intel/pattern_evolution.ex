defmodule PrismaticIssueIntel.PatternEvolution do
  @moduledoc """
  Tracks pattern classification history and detects distribution drift (Phase 5).

  ## 🇨🇿 Shrnutí

  Sleduje historii klasifikací patternů napříč issue artefakty. Umožňuje
  detekovat drift v distribuci patternů (např. náhlý nárůst `:performance`
  patternů) a heuristicky navrhuje nové patterny, pokud opakovaně
  klasifikujeme jako `:chore` issue se specifickými klíčovými slovy
  (např. `migration`, `upgrade`).

  ## English (technical body)

  In-process ETS-backed registry keyed by monotonic timestamp. Each
  record is a `t:classification_record/0`. Three analytic functions:

    * `aggregate_patterns/1` — frequency distribution over a time window
    * `detect_drift/0` — chi-square-free heuristic comparing recent 30-day
      vs lifetime distributions; flags shifts above a configurable
      threshold
    * `suggest_new_patterns/0` — keyword-cluster heuristic over classifications
      tagged as fallback patterns (`:chore`, `:misc`)

  ## Storage

  ETS table `:iintel_pattern_history` (`:ordered_set` keyed by
  `{monotonic_ns, ref}`). Owned by `PrismaticIssueIntel.EtsOwner` so the
  table outlives any individual caller process. The local
  `ensure_table/0` is a defensive fallback for tests that call
  `reset_all/0`. **In-memory only** — durable storage is a future
  enhancement (KuzuDB graph node).

  ## NMND compliance

  All heuristics are rule-based. No statistical inference packages; chi
  test approximation is hand-coded with documented thresholds.
  """

  @ets_table :iintel_pattern_history

  # Sliding window for "recent" vs "historical" comparison
  @recent_window_days 30
  @drift_threshold_pct 25
  # Minimum sample size before drift is statistically meaningful
  @min_drift_sample 10

  # Keyword cluster thresholds for new-pattern detection
  @min_chore_cluster_size 5

  @typedoc "Single classification entry."
  @type classification_record :: %{
          issue_id: String.t() | nil,
          pattern: atom(),
          confidence: float(),
          recorded_at: DateTime.t()
        }

  @typedoc "Time-window selector."
  @type time_window :: :all | :recent | {:days, pos_integer()}

  @typedoc "Pattern aggregation result."
  @type aggregation :: %{
          total: non_neg_integer(),
          distribution: %{atom() => non_neg_integer()},
          window: time_window()
        }

  @typedoc "Drift detection result."
  @type drift_result :: %{
          drifted: boolean(),
          shifts: [
            %{pattern: atom(), historical_pct: float(), recent_pct: float(), delta: float()}
          ],
          sample_size: non_neg_integer(),
          threshold_pct: number()
        }

  @typedoc "New-pattern suggestion."
  @type pattern_suggestion :: %{
          suggested_name: String.t(),
          parent_pattern: atom(),
          evidence_count: non_neg_integer(),
          example_issue_ids: [String.t()]
        }

  @doc """
  Record a classification event.

  `issue_id` may be nil (e.g., during dry-run); `confidence` must be in
  range `0.0..1.0`. The recorded_at timestamp is generated server-side
  to ensure consistent ordering.
  """
  @spec record_classification(String.t() | nil, atom(), float(), keyword()) ::
          {:ok, classification_record()}
  def record_classification(issue_id, pattern, confidence, opts \\ [])
      when (is_binary(issue_id) or is_nil(issue_id)) and is_atom(pattern) and is_float(confidence) and
             confidence >= 0.0 and confidence <= 1.0 do
    ensure_table()

    record = %{
      issue_id: issue_id,
      pattern: pattern,
      confidence: confidence,
      recorded_at: Keyword.get(opts, :recorded_at, DateTime.utc_now())
    }

    key = {System.monotonic_time(:nanosecond), make_ref()}
    true = :ets.insert(@ets_table, {key, record})
    {:ok, record}
  end

  @doc """
  Aggregate pattern frequencies over a time window.

  `time_window`:

    * `:all` (default) — entire history
    * `:recent` — last `#{@recent_window_days}` days
    * `{:days, n}` — last `n` days
  """
  @spec aggregate_patterns(time_window()) :: aggregation()
  def aggregate_patterns(window \\ :all) do
    ensure_table()
    cutoff = window_cutoff(window)

    distribution =
      all_records()
      |> Enum.filter(fn r -> within_window?(r, cutoff) end)
      |> Enum.frequencies_by(& &1.pattern)

    %{
      total: Map.values(distribution) |> Enum.sum(),
      distribution: distribution,
      window: window
    }
  end

  @doc """
  Detect pattern distribution drift between recent (#{@recent_window_days}-day)
  and historical (all-time) windows.

  Drift is flagged when any pattern's share shifts by more than
  `#{@drift_threshold_pct}` percentage points AND total sample size is
  at least `#{@min_drift_sample}`.
  """
  @spec detect_drift() :: drift_result()
  def detect_drift do
    historical = aggregate_patterns(:all)
    recent = aggregate_patterns(:recent)

    shifts =
      if historical.total < @min_drift_sample do
        []
      else
        compute_shifts(historical, recent)
      end

    %{
      drifted: Enum.any?(shifts, fn s -> abs(s.delta) >= @drift_threshold_pct end),
      shifts: shifts,
      sample_size: historical.total,
      threshold_pct: @drift_threshold_pct
    }
  end

  @doc """
  Suggest new pattern names based on keyword clusters in fallback classifications.

  Heuristic: if ≥#{@min_chore_cluster_size} classifications tagged as
  `:chore` or `:misc` share a keyword in their issue_id (e.g.,
  "migration", "upgrade"), suggest a new pattern atom.

  Returns empty list when no clusters cross the threshold.
  """
  @spec suggest_new_patterns() :: [pattern_suggestion()]
  def suggest_new_patterns do
    fallback_patterns = [:chore, :misc, :other, :unknown]

    fallbacks =
      all_records()
      |> Enum.filter(fn r -> r.pattern in fallback_patterns end)
      |> Enum.filter(fn r -> is_binary(r.issue_id) end)

    clusters_by_keyword =
      fallbacks
      |> Enum.flat_map(fn r ->
        r.issue_id |> extract_keywords() |> Enum.map(fn kw -> {kw, r} end)
      end)
      |> Enum.group_by(fn {kw, _r} -> kw end, fn {_kw, r} -> r end)

    clusters_by_keyword
    |> Enum.filter(fn {_kw, recs} -> length(recs) >= @min_chore_cluster_size end)
    |> Enum.map(fn {kw, recs} ->
      %{
        suggested_name: kw,
        parent_pattern: recs |> hd() |> Map.fetch!(:pattern),
        evidence_count: length(recs),
        example_issue_ids: recs |> Enum.map(& &1.issue_id) |> Enum.take(5)
      }
    end)
    |> Enum.sort_by(& &1.evidence_count, :desc)
  end

  @doc """
  Reset the pattern history table (test helper).
  """
  @spec reset_all() :: :ok
  def reset_all do
    case :ets.whereis(@ets_table) do
      :undefined -> :ok
      _ref -> :ets.delete(@ets_table) && :ok
    end
  end

  @doc "Returns the recent-window size in days."
  @spec recent_window_days() :: pos_integer()
  def recent_window_days, do: @recent_window_days

  @doc "Returns the drift detection threshold (percentage points)."
  @spec drift_threshold_pct() :: number()
  def drift_threshold_pct, do: @drift_threshold_pct

  # ── Internal helpers ──────────────────────────────────────────────

  @spec ensure_table() :: :ok
  defp ensure_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:ordered_set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  @spec all_records() :: [classification_record()]
  defp all_records do
    ensure_table()

    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_key, record} -> record end)
  end

  @spec window_cutoff(time_window()) :: DateTime.t() | :no_cutoff
  defp window_cutoff(:all), do: :no_cutoff

  defp window_cutoff(:recent) do
    DateTime.utc_now() |> DateTime.add(-@recent_window_days * 86_400, :second)
  end

  defp window_cutoff({:days, n}) when is_integer(n) and n > 0 do
    DateTime.utc_now() |> DateTime.add(-n * 86_400, :second)
  end

  @spec within_window?(classification_record(), DateTime.t() | :no_cutoff) :: boolean()
  defp within_window?(_record, :no_cutoff), do: true

  defp within_window?(%{recorded_at: %DateTime{} = ts}, %DateTime{} = cutoff),
    do: DateTime.compare(ts, cutoff) != :lt

  defp within_window?(_, _), do: false

  @spec compute_shifts(aggregation(), aggregation()) :: [map()]
  defp compute_shifts(historical, recent) do
    h_total = historical.total
    r_total = recent.total

    all_patterns =
      MapSet.union(
        MapSet.new(Map.keys(historical.distribution)),
        MapSet.new(Map.keys(recent.distribution))
      )

    Enum.map(all_patterns, fn pattern ->
      h_pct = pct(Map.get(historical.distribution, pattern, 0), h_total)
      r_pct = pct(Map.get(recent.distribution, pattern, 0), r_total)

      %{
        pattern: pattern,
        historical_pct: h_pct,
        recent_pct: r_pct,
        delta: r_pct - h_pct
      }
    end)
    |> Enum.sort_by(fn s -> abs(s.delta) end, :desc)
  end

  @spec pct(non_neg_integer(), non_neg_integer()) :: float()
  defp pct(_count, 0), do: 0.0
  defp pct(count, total), do: Float.round(count / total * 100, 2)

  @spec extract_keywords(String.t()) :: [String.t()]
  defp extract_keywords(issue_id) when is_binary(issue_id) do
    # Heuristic: tokenize by non-alphanumeric, drop short/numeric tokens
    issue_id
    |> String.downcase()
    |> String.split(~r/[^a-z]+/u, trim: true)
    |> Enum.filter(fn tok -> String.length(tok) >= 5 end)
    |> Enum.uniq()
  end
end
