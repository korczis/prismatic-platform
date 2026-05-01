# TACH:EXEMPT - Mix task is a thin wrapper around PrismaticBrowser.E2E.Runner
# (which has its own test suite). The task itself only parses CLI args.
defmodule Mix.Tasks.Prismatic.E2e.Browser do
  @shortdoc "Run end-to-end browser scenarios against a running Phoenix server"

  @moduledoc """
  Run end-to-end browser scenarios against a running Phoenix server.

  Drives real browser sessions through the `PrismaticBrowser` Playwright bridge,
  exercises Phoenix LiveView routes, and writes a machine-readable + human
  report along with screenshots and DOM snapshots.

  ## Prerequisites

      # Phoenix dev server must be running on the target port (default 4000)
      mix phx.server

      # Node bridge dependencies must be installed once:
      cd apps/prismatic_browser/priv/playwright_bridge
      npm install
      npx playwright install chromium

  ## Usage

      mix prismatic.e2e.browser
      mix prismatic.e2e.browser --base-url=http://localhost:4000
      mix prismatic.e2e.browser --headed
      mix prismatic.e2e.browser --scenario=health_check
      mix prismatic.e2e.browser --scenario=corporate_dd_landing

  ## Options

      --base-url URL       Phoenix endpoint to test (env: PRISMATIC_BROWSER_BASE_URL,
                           default: http://localhost:4000)
      --headed             Run with a visible browser window
                           (env: PRISMATIC_BROWSER_HEADLESS=false)
      --scenario NAME      Run a single scenario by name. Repeatable.
                           (default: all built-in scenarios)
      --artifact-dir PATH  Override artifact root
                           (env: PRISMATIC_E2E_ARTIFACT_DIR,
                            default: tmp/e2e/browser)
      --quiet              Reduce log verbosity

  ## Exit code

  The task exits with code 0 only if every scenario passes. Any scenario
  failure, JS console error, page error, or HTTP 5xx response causes a
  non-zero exit.
  """

  use Mix.Task

  alias PrismaticBrowser.E2E.Runner
  alias PrismaticBrowser.E2E.Scenarios.{CfoDemoWedge, CorporateDdLanding, HealthCheck}

  @switches [
    base_url: :string,
    headed: :boolean,
    scenario: [:string, :keep],
    artifact_dir: :string,
    quiet: :boolean
  ]

  @aliases [b: :base_url, s: :scenario]

  @scenario_registry %{
    "health_check" => HealthCheck,
    "corporate_dd_landing" => CorporateDdLanding,
    "cfo_demo_wedge" => CfoDemoWedge
  }

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:quiet], do: Logger.configure(level: :warning), else: :ok

    Mix.Task.run("app.start")

    runner_opts = build_runner_opts(opts)

    case Runner.run(runner_opts) do
      {:ok, %{status: :passed, artifact_dir: dir}} ->
        Mix.shell().info("\n[E2E] PASSED — report at #{Path.join(dir, "report.md")}")
        :ok

      {:ok, %{status: :failed, artifact_dir: dir}} ->
        Mix.shell().error("\n[E2E] FAILED — see #{Path.join(dir, "report.md")}")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("[E2E] runner aborted: #{inspect(reason)}")
        exit({:shutdown, 2})
    end
  end

  defp build_runner_opts(opts) do
    base = []

    base =
      case opts[:base_url] do
        nil -> base
        url -> [{:base_url, url} | base]
      end

    base =
      case opts[:artifact_dir] do
        nil -> base
        dir -> [{:artifact_dir, dir} | base]
      end

    base =
      case opts[:headed] do
        true -> [{:headless, false} | base]
        _ -> base
      end

    case Keyword.get_values(opts, :scenario) do
      [] -> base
      names -> [{:scenarios, resolve_scenarios(names)} | base]
    end
  end

  defp resolve_scenarios(names) do
    Enum.map(names, fn name ->
      case Map.fetch(@scenario_registry, name) do
        {:ok, mod} ->
          mod

        :error ->
          Mix.raise(
            "unknown scenario '#{name}' (known: #{@scenario_registry |> Map.keys() |> Enum.sort() |> Enum.join(", ")})"
          )
      end
    end)
  end
end
