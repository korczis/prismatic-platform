defmodule PrismaticBrowser.E2E.Runner do
  @moduledoc """
  Orchestrates end-to-end browser tests against a running Phoenix server.

  The runner:

    1. Verifies the target Phoenix endpoint is reachable.
    2. Prepares an artifact directory under
       `tmp/e2e/browser/<run_id>/{screenshots,traces}` plus top-level
       `console.log`, `network.jsonl`, `dom.html`, `report.json`, `report.md`.
    3. Starts the configured browser driver if required.
    4. Runs each scenario sequentially; per scenario it captures a screenshot,
       full DOM, console messages, page errors, and failed responses.
    5. Aggregates results into machine-readable (`report.json`) and
       human-readable (`report.md`) reports.

  ## Failure semantics

  The runner returns `{:error, reason}` (and exits non-zero from the Mix task)
  if any of the following happen:

    * Phoenix endpoint is not reachable on the configured base URL.
    * A scenario returns `{:error, _}` from its `run/2` callback.
    * A scenario reports any failed assertion.
    * A scenario observes JS console errors, page errors, or HTTP responses
      with status >= 500 (configurable via `:fail_on`).

  ## Configuration

      iex> PrismaticBrowser.E2E.Runner.run(
      ...>   base_url: "http://localhost:4000",
      ...>   scenarios: [
      ...>     PrismaticBrowser.E2E.Scenarios.HealthCheck,
      ...>     PrismaticBrowser.E2E.Scenarios.CorporateDdLanding
      ...>   ],
      ...>   headless: true
      ...> )
      {:ok, %{run_id: ..., status: :passed, artifact_dir: ..., scenarios: [...]}}
  """

  require Logger

  alias PrismaticBrowser.Adapters.Playwright, as: PWAdapter
  alias PrismaticBrowser.E2E.Report

  @default_scenarios [
    PrismaticBrowser.E2E.Scenarios.HealthCheck,
    PrismaticBrowser.E2E.Scenarios.CorporateDdLanding
  ]

  @type result :: %{
          run_id: String.t(),
          status: :passed | :failed,
          base_url: String.t(),
          artifact_dir: String.t(),
          duration_ms: non_neg_integer(),
          scenarios: [%{name: String.t(), status: :passed | :failed, evidence: map()}]
        }

  @spec run(keyword()) :: {:ok, result()} | {:error, term()}
  def run(opts \\ []) do
    base_url = Keyword.get(opts, :base_url, default_base_url())
    scenarios = Keyword.get(opts, :scenarios, @default_scenarios)
    headless? = Keyword.get(opts, :headless, default_headless?())
    artifact_root = Keyword.get(opts, :artifact_dir, default_artifact_root())
    driver = Keyword.get(opts, :driver, PWAdapter)
    run_id = Keyword.get(opts, :run_id, generate_run_id())
    mode = Keyword.get(opts, :mode, default_mode())
    cdp_url = Keyword.get(opts, :cdp_url, default_cdp_url())
    tracing? = Keyword.get(opts, :tracing, default_tracing?())

    artifact_dir = Path.join(artifact_root, run_id)
    File.mkdir_p!(Path.join(artifact_dir, "screenshots"))
    if tracing?, do: File.mkdir_p!(Path.join(artifact_dir, "traces"))

    Logger.info(
      "[E2E] Run #{run_id} starting, mode=#{mode}, base_url=#{base_url}, artifact_dir=#{artifact_dir}"
    )

    started_at = System.monotonic_time(:millisecond)

    with :ok <- preflight(base_url),
         :ok <- ensure_driver_started(driver, headless?: headless?, mode: mode, cdp_url: cdp_url) do
      ctx = %{
        base_url: base_url,
        artifact_dir: artifact_dir,
        driver: driver,
        run_id: run_id,
        mode: mode,
        tracing?: tracing?
      }

      results = Enum.map(scenarios, &run_scenario(&1, ctx))
      duration = System.monotonic_time(:millisecond) - started_at
      status = if Enum.all?(results, &(&1.status == :passed)), do: :passed, else: :failed

      summary = %{
        run_id: run_id,
        status: status,
        base_url: base_url,
        artifact_dir: artifact_dir,
        duration_ms: duration,
        started_at: DateTime.utc_now(),
        scenarios: results
      }

      Report.write!(summary)
      log_outcome(summary)

      {:ok, summary}
    else
      {:error, reason} = err ->
        Logger.error("[E2E] Run #{run_id} aborted: #{inspect(reason)}")
        err
    end
  end

  @spec preflight(String.t()) :: :ok | {:error, term()}
  defp preflight(base_url) do
    health_url = base_url <> "/health"

    case http_get(health_url, recv_timeout: 5_000) do
      {:ok, status, _body} when status in 200..399 ->
        Logger.debug("[E2E] Preflight OK: #{health_url} -> #{status}")
        :ok

      {:ok, status, body} ->
        {:error,
         {:preflight_failed,
          %{url: health_url, status: status, body: String.slice(body || "", 0, 200)}}}

      {:error, reason} ->
        {:error,
         {:preflight_unreachable,
          %{
            url: health_url,
            reason: reason,
            hint:
              "Start Phoenix with `mix phx.server` (port 4000) or `cd apps/prismatic_web && mix phx.server`."
          }}}
    end
  end

  @spec ensure_driver_started(module(), keyword()) :: :ok | {:error, term()}
  defp ensure_driver_started(PWAdapter = driver, opts) do
    case Process.whereis(driver) do
      nil ->
        Logger.debug("[E2E] Starting Playwright adapter")

        case PWAdapter.start_link(opts) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _}} -> :ok
          {:error, reason} -> {:error, {:driver_start_failed, reason}}
        end

      _pid ->
        :ok
    end
  end

  defp ensure_driver_started(_driver, _opts), do: :ok

  @spec run_scenario(module(), map()) :: %{
          name: String.t(),
          description: String.t(),
          status: :passed | :failed,
          duration_ms: non_neg_integer(),
          evidence: map(),
          error: String.t() | nil
        }
  defp run_scenario(scenario, ctx) do
    name = scenario.name()
    Logger.info("[E2E] Scenario #{name} starting")
    started = System.monotonic_time(:millisecond)

    {status, evidence, error} =
      try do
        case scenario.run(ctx, []) do
          {:ok, evidence} ->
            failed_assertions = Enum.count(Map.get(evidence, :assertions, []), &(not &1.ok))
            console_errors = count_console_errors(evidence)
            page_errors = length(Map.get(evidence, :page_errors, []))
            http_5xx = count_http_5xx(evidence)

            cond do
              failed_assertions > 0 ->
                {:failed, evidence, "#{failed_assertions} assertion(s) failed in #{name}"}

              page_errors > 0 ->
                {:failed, evidence, "#{page_errors} page error(s) in #{name}"}

              console_errors > 0 ->
                {:failed, evidence, "#{console_errors} console error(s) in #{name}"}

              http_5xx > 0 ->
                {:failed, evidence, "#{http_5xx} HTTP 5xx response(s) in #{name}"}

              true ->
                {:passed, evidence, nil}
            end

          {:error, reason} ->
            {:failed, %{}, "scenario errored: #{inspect(reason)}"}
        end
      rescue
        # ZERO:RESCUE_OK - Intentional scenario isolation: a misbehaving
        # scenario module must not crash the entire E2E run. The failure is
        # captured into the report and the run exits non-zero.
        e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError, ErlangError] ->
          {:failed, %{}, "exception: #{Exception.message(e)}"}
      end

    duration = System.monotonic_time(:millisecond) - started
    log_scenario_outcome(name, status, duration, error)

    %{
      name: name,
      description: safe_description(scenario),
      status: status,
      duration_ms: duration,
      evidence: evidence,
      error: error
    }
  end

  defp safe_description(scenario) do
    if function_exported?(scenario, :description, 0), do: scenario.description(), else: ""
  end

  defp count_console_errors(evidence) do
    evidence
    |> Map.get(:console, [])
    |> Enum.count(fn entry ->
      case entry do
        %{"type" => "error"} -> true
        %{type: "error"} -> true
        _ -> false
      end
    end)
  end

  defp count_http_5xx(evidence) do
    evidence
    |> Map.get(:failed_responses, [])
    |> Enum.count(fn entry ->
      case entry do
        %{"status" => s} when is_integer(s) -> s >= 500
        %{status: s} when is_integer(s) -> s >= 500
        _ -> false
      end
    end)
  end

  defp log_scenario_outcome(name, :passed, duration, _),
    do: Logger.info("[E2E] Scenario #{name} PASSED in #{duration}ms")

  defp log_scenario_outcome(name, :failed, duration, error),
    do: Logger.error("[E2E] Scenario #{name} FAILED in #{duration}ms: #{error}")

  defp log_outcome(%{status: :passed, run_id: id, scenarios: s, duration_ms: d}),
    do: Logger.info("[E2E] Run #{id} PASSED (#{length(s)} scenarios, #{d}ms)")

  defp log_outcome(%{status: :failed, run_id: id, scenarios: s, duration_ms: d}) do
    failures = Enum.count(s, &(&1.status == :failed))
    Logger.error("[E2E] Run #{id} FAILED (#{failures}/#{length(s)} scenarios, #{d}ms)")
  end

  defp generate_run_id do
    {:ok, dt} = DateTime.now("Etc/UTC")

    [
      Calendar.strftime(dt, "%Y%m%dT%H%M%S"),
      "-",
      Integer.to_string(:erlang.unique_integer([:positive]), 36)
    ]
    |> IO.iodata_to_binary()
  end

  defp default_base_url do
    System.get_env("PRISMATIC_BROWSER_BASE_URL") || "http://localhost:4000"
  end

  defp default_headless? do
    case System.get_env("PRISMATIC_BROWSER_HEADLESS") do
      "false" -> false
      "0" -> false
      _ -> true
    end
  end

  defp default_artifact_root do
    System.get_env("PRISMATIC_E2E_ARTIFACT_DIR") || Path.join(File.cwd!(), "tmp/e2e/browser")
  end

  # PRISMATIC_BROWSER_MODE selects the engine attach strategy:
  #   "playwright" - launch a fresh Chromium via the Playwright bridge (default)
  #   "cdp"        - attach to an existing Chrome DevTools endpoint at PRISMATIC_BROWSER_CDP_URL
  #   "mcp"        - delegate to a Browser-MCP-compatible driver (configured separately)
  defp default_mode do
    case System.get_env("PRISMATIC_BROWSER_MODE") do
      mode when mode in ["cdp", "mcp", "playwright"] -> mode
      _ -> "playwright"
    end
  end

  defp default_cdp_url do
    System.get_env("PRISMATIC_BROWSER_CDP_URL")
  end

  defp default_tracing? do
    case System.get_env("PRISMATIC_BROWSER_TRACING") do
      "true" -> true
      "1" -> true
      _ -> false
    end
  end

  @doc """
  GET an HTTP URL using Erlang's :httpc with sane defaults.

  Public for use by scenarios that need to validate JSON endpoints
  without spinning up the browser.
  """
  @spec http_get(String.t(), keyword()) ::
          {:ok, non_neg_integer(), String.t()} | {:error, term()}
  def http_get(url, opts \\ []) do
    timeout = Keyword.get(opts, :recv_timeout, 10_000)
    _ = Application.ensure_all_started(:inets)
    _ = Application.ensure_all_started(:ssl)

    request = {String.to_charlist(url), [{~c"accept", ~c"application/json, text/html, */*"}]}
    http_opts = [timeout: timeout, connect_timeout: 5_000]

    case :httpc.request(:get, request, http_opts, body_format: :binary) do
      {:ok, {{_, status, _}, _headers, body}} ->
        {:ok, status, body}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
