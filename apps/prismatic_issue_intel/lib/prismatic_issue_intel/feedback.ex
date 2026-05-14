defmodule PrismaticIssueIntel.Feedback do
  @moduledoc """
  Feedback ingestion store for the Issue Intelligence self-evolution loop (Phase 5).

  ## 🇨🇿 Shrnutí

  Modul pro zaznamenávání zpětné vazby k vytvořeným issue artefaktům.
  Zpětná vazba pochází od reviewerů, CI běhů, pre-commit hooků nebo
  runtime telemetrie. Každý záznam obsahuje typ, závažnost, důkazy
  (commit SHA, telemetry ID) a volitelný návrh na zlepšení.

  ## English (technical body)

  Lightweight in-process ETS-backed feedback registry keyed by `issue_id`.
  Stores `t:t/0` records that downstream modules (`Correlation`,
  `Refinement`, `PatternEvolution`) consume to suggest improvements to
  the issue scoring/classification system.

  ## Feedback types (canonical taxonomy)

    * `:reviewer` — human review comment on the issue body
    * `:implementation_outcome` — fix landed; what worked/didn't
    * `:regression` — regression test caught a recurrence
    * `:rollback` — production rollback linked to this issue
    * `:production_incident` — live incident attributed to this fix
    * `:merge_conflict` — implementation hit merge conflict
    * `:ai_confusion` — AI agent misinterpreted issue body
    * `:missing_context` — issue lacked critical context for execution

  ## Storage

  ETS table `:iintel_feedback` (`:bag` — multiple records per `issue_id`,
  public, named). Owned by `PrismaticIssueIntel.EtsOwner`, which creates
  the table on application boot and supervises its lifecycle for the
  lifetime of the BEAM node — caller deaths do **not** destroy stored
  feedback. The local `ensure_table/0` below is a defensive fallback for
  tests that explicitly call `reset_all/0`.

  **NOT persisted across BEAM restarts in this Phase 5 iteration** —
  durable storage (KuzuDB, Postgres) is a future enhancement.

  ## Example

      iex> alias PrismaticIssueIntel.Feedback
      iex> fb = Feedback.new("issue-123", :reviewer,
      ...>   severity: :medium,
      ...>   evidence: %{comment_id: "gh-comment-456"},
      ...>   suggestion: "Add link to ADR-0042",
      ...>   reporter: :human)
      iex> {:ok, _} = Feedback.record(fb)
      iex> Feedback.list("issue-123") |> length()
      1
  """

  @ets_table :iintel_feedback

  @valid_feedback_types ~w(
    reviewer
    implementation_outcome
    regression
    rollback
    production_incident
    merge_conflict
    ai_confusion
    missing_context
  )a

  @valid_severities ~w(low medium high critical)a
  @valid_reporters ~w(human ci hook runtime)a

  @typedoc "Feedback type — see module doc taxonomy."
  @type feedback_type ::
          :reviewer
          | :implementation_outcome
          | :regression
          | :rollback
          | :production_incident
          | :merge_conflict
          | :ai_confusion
          | :missing_context

  @typedoc "Severity of the feedback signal."
  @type severity :: :low | :medium | :high | :critical

  @typedoc "Source agent that produced the feedback."
  @type reporter :: :human | :ci | :hook | :runtime

  defstruct [
    :issue_id,
    :feedback_type,
    :severity,
    :evidence,
    :suggestion,
    :recorded_at,
    :reporter
  ]

  @typedoc "Feedback record."
  @type t :: %__MODULE__{
          issue_id: String.t(),
          feedback_type: feedback_type(),
          severity: severity(),
          evidence: map(),
          suggestion: String.t() | nil,
          recorded_at: DateTime.t(),
          reporter: reporter()
        }

  @doc """
  Build a feedback record without persisting it.

  Required: `issue_id` (binary), `feedback_type` (atom from taxonomy).

  Options:

    * `:severity` (default `:medium`) — `:low | :medium | :high | :critical`
    * `:evidence` (default `%{}`) — proof map (commit SHAs, telemetry IDs)
    * `:suggestion` (default `nil`) — optional improvement suggestion
    * `:reporter` (default `:human`) — `:human | :ci | :hook | :runtime`
    * `:recorded_at` (default `DateTime.utc_now/0`) — override timestamp
  """
  @spec new(String.t(), feedback_type(), keyword()) :: t()
  def new(issue_id, feedback_type, opts \\ [])
      when is_binary(issue_id) and feedback_type in @valid_feedback_types do
    severity = Keyword.get(opts, :severity, :medium)
    reporter = Keyword.get(opts, :reporter, :human)

    unless severity in @valid_severities do
      raise ArgumentError,
            "invalid severity #{inspect(severity)} — expected one of #{inspect(@valid_severities)}"
    end

    unless reporter in @valid_reporters do
      raise ArgumentError,
            "invalid reporter #{inspect(reporter)} — expected one of #{inspect(@valid_reporters)}"
    end

    %__MODULE__{
      issue_id: issue_id,
      feedback_type: feedback_type,
      severity: severity,
      evidence: Keyword.get(opts, :evidence, %{}),
      suggestion: Keyword.get(opts, :suggestion),
      recorded_at: Keyword.get(opts, :recorded_at, DateTime.utc_now()),
      reporter: reporter
    }
  end

  @doc """
  Persist a feedback record in the per-session ETS store.

  Returns `{:ok, feedback}` on success, `{:error, reason}` on failure
  (e.g., malformed record). Multiple records per `issue_id` are allowed
  (`:bag` semantics).
  """
  @spec record(t()) :: {:ok, t()} | {:error, term()}
  def record(%__MODULE__{issue_id: id} = feedback) when is_binary(id) do
    ensure_table()
    true = :ets.insert(@ets_table, {id, feedback})
    {:ok, feedback}
  end

  def record(other), do: {:error, {:invalid_feedback_struct, other}}

  @doc """
  Return all feedback records for a given `issue_id`.

  Records are returned in insertion order (ETS `:bag` preserves
  insert order for same-key entries within a single process).
  Empty list if no records exist.
  """
  @spec list(String.t()) :: [t()]
  def list(issue_id) when is_binary(issue_id) do
    ensure_table()

    @ets_table
    |> :ets.lookup(issue_id)
    |> Enum.map(fn {^issue_id, feedback} -> feedback end)
  end

  @doc """
  Aggregate feedback statistics for an `issue_id`.

  Returns:

      %{
        feedback_count: non_neg_integer(),
        severity_distribution: %{severity() => non_neg_integer()},
        types: [feedback_type()],
        reporters: [reporter()],
        highest_severity: severity() | :none
      }
  """
  @spec aggregate(String.t()) :: %{
          feedback_count: non_neg_integer(),
          severity_distribution: %{severity() => non_neg_integer()},
          types: [feedback_type()],
          reporters: [reporter()],
          highest_severity: severity() | :none
        }
  def aggregate(issue_id) when is_binary(issue_id) do
    entries = list(issue_id)

    %{
      feedback_count: length(entries),
      severity_distribution: severity_distribution(entries),
      types: entries |> Enum.map(& &1.feedback_type) |> Enum.uniq(),
      reporters: entries |> Enum.map(& &1.reporter) |> Enum.uniq(),
      highest_severity: highest_severity(entries)
    }
  end

  @doc """
  Clear all feedback for a given `issue_id`.

  Returns the number of records deleted. Primarily used by tests; in
  production, feedback is append-only.
  """
  @spec clear(String.t()) :: non_neg_integer()
  def clear(issue_id) when is_binary(issue_id) do
    ensure_table()
    count = length(list(issue_id))
    :ets.delete(@ets_table, issue_id)
    count
  end

  @doc """
  Drop the entire feedback table (test helper).

  Returns `:ok` whether the table existed or not.
  """
  @spec reset_all() :: :ok
  def reset_all do
    case :ets.whereis(@ets_table) do
      :undefined -> :ok
      _ref -> :ets.delete(@ets_table) && :ok
    end
  end

  @doc "Returns the canonical list of valid feedback types."
  @spec valid_feedback_types() :: [feedback_type()]
  def valid_feedback_types, do: @valid_feedback_types

  @doc "Returns the canonical list of valid severities (ascending)."
  @spec valid_severities() :: [severity()]
  def valid_severities, do: @valid_severities

  @doc "Returns the canonical list of valid reporters."
  @spec valid_reporters() :: [reporter()]
  def valid_reporters, do: @valid_reporters

  # ── Internal helpers ──────────────────────────────────────────────

  @spec ensure_table() :: :ok
  defp ensure_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        # `:bag` allows multiple records per key without overwrite
        :ets.new(@ets_table, [:bag, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  @spec severity_distribution([t()]) :: %{severity() => non_neg_integer()}
  defp severity_distribution(entries) do
    base = Map.new(@valid_severities, fn s -> {s, 0} end)

    Enum.reduce(entries, base, fn %__MODULE__{severity: sev}, acc ->
      Map.update!(acc, sev, &(&1 + 1))
    end)
  end

  @spec highest_severity([t()]) :: severity() | :none
  defp highest_severity([]), do: :none

  defp highest_severity(entries) do
    rank = %{critical: 4, high: 3, medium: 2, low: 1}

    entries
    |> Enum.map(& &1.severity)
    |> Enum.max_by(fn sev -> Map.fetch!(rank, sev) end)
  end
end
