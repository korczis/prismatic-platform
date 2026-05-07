defmodule Prismatic.Observability.AutohealBridge do
  @moduledoc """
  Bridge between the persisted observability event stream and the
  platform's autoheal/autoevolve subsystems.

  Autoheal needs answers to a small set of questions:

    * **What failed?** — an event or fingerprint cluster
    * **Where?** — module / function / line / subsystem
    * **How often?** — count in last N minutes
    * **Since when?** — first seen
    * **Is it recurring?** — count > threshold
    * **Is it getting worse?** — slope of recent counts
    * **What remediation is suggested?** — `RemediationHint`
    * **Which files/configs are likely involved?** — best-effort hint

  This module is **read-only** — it does not write to the event store
  or trigger remediations. It just answers questions. Higher-level
  autoheal modules consume these answers and decide what to do.

  ## Failure classification

  Events are classified by the heuristics in
  `Prismatic.Observability.FailureClassifier`. Common categories:

    * `:startup_zero_load` — "loaded 0 sources" / "expected ~N got 0"
    * `:storage_lock` — "DB lock" / "duckdb is locked"
    * `:websocket_failure` — channel join/handle_in failures
    * `:crash_loop` — same fingerprint > N in M minutes
    * `:repeated_warning` — non-error warning recurring
    * `:unknown_error` — error level, no specific pattern
  """

  alias Prismatic.Observability.FailureClassifier
  alias Prismatic.Observability.Queries
  alias Prismatic.Observability.RemediationHint

  @default_window_minutes 30

  @doc """
  Returns up to `limit` autoheal candidates from the last
  `window_minutes`. Each candidate is enriched with classification
  and a remediation hint.

  Output shape:

      %{
        fingerprint: "1a4d…",
        sample: %LogEvent{},
        count: 42,
        first_seen: ~U[…],
        last_seen: ~U[…],
        max_severity: 80,
        classification: :crash_loop,
        remediation_hint: %{summary: "...", files: [...], configs: [...]}
      }
  """
  @spec candidates(repo :: module(), keyword()) :: [map()]
  def candidates(repo \\ Prismatic.Repo, opts \\ []) do
    window_minutes = Keyword.get(opts, :window_minutes, @default_window_minutes)
    limit = Keyword.get(opts, :limit, 25)

    since = DateTime.utc_now() |> DateTime.add(-window_minutes * 60, :second)

    repo
    |> Queries.top_fingerprints(since, limit)
    |> Enum.map(fn row -> enrich_candidate(repo, row) end)
    |> Enum.filter(fn c -> c.count > 0 end)
  end

  @doc """
  Status report for a specific fingerprint:

      %{
        what: "...",
        where: %{module: ..., function: ...},
        how_often: 42,
        since_when: ~U[…],
        recurring: true,
        worsening: true | false | :unknown,
        classification: :startup_zero_load,
        remediation_hint: %{...}
      }
  """
  @spec inspect_fingerprint(repo :: module(), String.t()) :: map() | nil
  def inspect_fingerprint(repo \\ Prismatic.Repo, fingerprint) when is_binary(fingerprint) do
    case Queries.fingerprint_cluster(repo, fingerprint, 5) do
      %{count: 0} ->
        nil

      cluster ->
        sample = List.first(cluster.sample)
        classification = FailureClassifier.classify(sample)

        worsening = trend(repo, fingerprint)

        %{
          what: sample && sample.message,
          where: %{
            module: sample && sample.module,
            function: sample && sample.function,
            line: sample && sample.line,
            subsystem: sample && sample.subsystem
          },
          how_often: cluster.count,
          since_when: cluster.first_seen,
          last_seen: cluster.last_seen,
          recurring: cluster.count >= 3,
          worsening: worsening,
          classification: classification,
          remediation_hint: RemediationHint.for_classification(classification, sample)
        }
    end
  end

  @doc """
  Quick severity probe: did the autoheal candidate count grow in the
  last 5 minutes vs. the previous 5 minutes?

  Returns `true | false | :unknown`.
  """
  @spec trend(repo :: module(), String.t()) :: boolean() | :unknown
  def trend(repo \\ Prismatic.Repo, fingerprint) do
    now = DateTime.utc_now()
    window_a_start = DateTime.add(now, -5 * 60, :second)
    window_b_start = DateTime.add(now, -10 * 60, :second)

    a_count = Queries.count(repo, [{:fingerprint, fingerprint}, {:since, window_a_start}])

    b_count =
      Queries.count(repo, [
        {:fingerprint, fingerprint},
        {:since, window_b_start},
        {:until, window_a_start}
      ])

    cond do
      a_count == 0 and b_count == 0 -> :unknown
      a_count > b_count -> true
      true -> false
    end
  rescue
    _ -> :unknown
  end

  # ---- private

  defp enrich_candidate(repo, %{fingerprint: fp} = row) do
    cluster = Queries.fingerprint_cluster(repo, fp, 1)
    sample = List.first(cluster.sample)
    classification = FailureClassifier.classify(sample)

    %{
      fingerprint: fp,
      sample: sample,
      count: row.count,
      level: row.level,
      first_seen: cluster.first_seen,
      last_seen: row.last_seen,
      max_severity: row.max_severity,
      classification: classification,
      remediation_hint: RemediationHint.for_classification(classification, sample)
    }
  end

  defp enrich_candidate(_repo, _row), do: %{count: 0}
end
