defmodule Prismatic.Observability.RemediationHint do
  @moduledoc """
  Static remediation playbooks keyed by `FailureClassifier` category.

  Each hint surfaces:

    * `summary` — one-line human description of what's likely wrong
    * `files` — list of file globs / paths likely involved
    * `configs` — list of config keys likely involved
    * `actions` — list of suggested operator actions
    * `runbook` — relative link to the runbook page if one exists

  Hints are intentionally **not magic AI** — they're authored facts
  derived from the audit and ongoing platform incidents. New
  classifications add a new clause; broken playbooks edit the existing
  clause. Stable across deploys.
  """

  alias Prismatic.Observability.LogEvent

  @runbook "docs/runbooks/debugging-production.md"

  @type hint :: %{
          summary: String.t(),
          files: [String.t()],
          configs: [String.t()],
          actions: [String.t()],
          runbook: String.t()
        }

  @spec for_classification(atom() | nil, LogEvent.t() | nil) :: hint()
  def for_classification(nil, _), do: blank()

  def for_classification(:startup_zero_load, sample) do
    %{
      summary:
        "A bootstrap phase reported 0 items where >0 were expected. " <>
          "Most likely a missing source directory or wrong cwd at boot.",
      files: list_paths(sample) ++ ["apps/prismatic/lib/prismatic/observability/bootstrap.ex"],
      configs: ["config :prismatic, Prismatic.OSINT.Enrichment, base_dir: ..."],
      actions: [
        "Verify the configured `base_dir` exists and is readable.",
        "Confirm `mix phx.server` was started from the repo root.",
        "Check the related `phase` metadata for the failing subsystem."
      ],
      runbook: @runbook
    }
  end

  def for_classification(:storage_lock, _sample) do
    %{
      summary: "A storage backend (DuckDB/Kuzu) reports a lock or busy condition.",
      files: ["apps/prismatic_storage_*/lib/", "apps/prismatic/lib/prismatic/storage/"],
      configs: ["config :prismatic, :storage_*"],
      actions: [
        "Stop conflicting processes / mix tasks holding the lock.",
        "On dev: remove stale `.lock` files in the data directory.",
        "Check if multiple BEAM nodes are sharing the same storage path."
      ],
      runbook: @runbook
    }
  end

  def for_classification(:websocket_failure, _sample) do
    %{
      summary:
        "Phoenix channel / LiveView socket fail or disconnect under load. Inspect " <>
          "transport metadata and reconnect storms.",
      files: [
        "apps/prismatic_web/lib/prismatic_web/endpoint.ex",
        "apps/prismatic_web/lib/prismatic_web/channels/"
      ],
      configs: ["config :prismatic_web, PrismaticWeb.Endpoint"],
      actions: [
        "Check upstream proxy / load-balancer websocket headers.",
        "Inspect `transport` metadata in correlated events.",
        "Look for accompanying CPU/memory pressure events."
      ],
      runbook: @runbook
    }
  end

  def for_classification(:ecto_timeout, _sample) do
    %{
      summary:
        "Ecto connection pool or query timeout. Either pool exhaustion " <>
          "or a long-running query holding a connection.",
      files: ["apps/prismatic/lib/prismatic/repo.ex"],
      configs: [
        "config :prismatic, Prismatic.Repo, pool_size: ...",
        "config :prismatic, Prismatic.Repo, queue_target: ..."
      ],
      actions: [
        "Inspect slow queries from observability events with " <>
          "duration_ms > 1000.",
        "Increase `pool_size` if queue_time spikes are recurring.",
        "Look for N+1 patterns in correlated request_id events."
      ],
      runbook: @runbook
    }
  end

  def for_classification(:source_missing, sample) do
    %{
      summary: "File or directory not found at runtime.",
      files: list_paths(sample),
      configs: [],
      actions: [
        "Verify the path exists and the BEAM has read permission.",
        "If the path is computed from `File.cwd!/0`, confirm the start cwd."
      ],
      runbook: @runbook
    }
  end

  def for_classification(:rate_limited, _sample) do
    %{
      summary: "Upstream service is rate-limiting our requests.",
      files: [],
      configs: [
        "config :prismatic, :rate_limit, ...",
        "Per-adapter HTTP client config"
      ],
      actions: [
        "Reduce concurrency for the affected adapter.",
        "Add backoff/retry middleware if missing.",
        "Check if a recent burst (cron, bulk import) is the trigger."
      ],
      runbook: @runbook
    }
  end

  def for_classification(:crash_loop, _sample) do
    %{
      summary: "Same fingerprint observed at high rate — process crash loop.",
      files: [],
      configs: [],
      actions: [
        "Inspect supervisor restart intensity for the affected supervisor.",
        "Look at the first occurrence in this fingerprint cluster — was a " <>
          "deploy or config change correlated?",
        "Consider temporary feature flag / circuit breaker."
      ],
      runbook: @runbook
    }
  end

  def for_classification(:repeated_warning, _sample) do
    %{
      summary: "Recurring warning. Not breaking, but worth investigating before it becomes one.",
      files: [],
      configs: [],
      actions: ["Triage during the next maintenance window."],
      runbook: @runbook
    }
  end

  def for_classification(:unknown_error, _sample) do
    %{
      summary: "Error without a recognized signature. Inspect the sample and stacktrace.",
      files: [],
      configs: [],
      actions: [
        "Open the event detail page and read the stacktrace.",
        "Check correlated request_id / trace_id timeline for context.",
        "If recurring, file an issue with the fingerprint."
      ],
      runbook: @runbook
    }
  end

  def for_classification(_, _), do: blank()

  defp blank do
    %{
      summary: "No remediation hint available.",
      files: [],
      configs: [],
      actions: [],
      runbook: @runbook
    }
  end

  # Best-effort path extraction from a log line.
  defp list_paths(%LogEvent{} = event) do
    msg = event.message || ""

    Regex.scan(~r{(/(?:home|var|tmp|opt|usr|etc|Users)/[\w./_-]+)}, msg)
    |> Enum.map(fn [_, p] -> p end)
    |> Enum.uniq()
  end

  defp list_paths(_), do: []
end
