# TACH:PROPERTY_OK - Formatter module with side-effects, not a pure function module
# DOCS:NO_DOC_OK - Benchee.Formatter callbacks (format/write) have @doc already
# OTEL:OK - Telemetry emission via Store integration
# KNOW:INTERNAL - Internal benchmark infrastructure, no external glossary needed
defmodule PrismaticWeb.QualityReports.BencheeFormatter do
  @moduledoc """
  Benchee formatter plugin that stores benchmark results in
  `PrismaticWeb.QualityReports.Store` for production dashboard display.

  ## Usage

  Add to your Benchee configuration:

      Benchee.run(
        %{"my_function" => fn -> my_function() end},
        formatters: [
          Benchee.Formatters.Console,
          {PrismaticWeb.QualityReports.BencheeFormatter, app: :my_app}
        ]
      )

  ## Options

  - `:app` - Application name (atom), defaults to `:unknown`
  """

  # Benchee.Formatter behaviour - only available in :test env (Benchee is a test-only dependency)

  alias PrismaticWeb.QualityReports.Store

  @doc """
  Formats Benchee results and stores them in the QualityReports.Store.

  ## Parameters

  - `suite` - Benchee suite with scenarios and statistics
  - `opts` - Keyword options (`:app` for application name)
  """
  @spec format(Benchee.Suite.t(), keyword()) :: Benchee.Suite.t()
  def format(%{scenarios: scenarios} = suite, opts \\ []) do
    app = Keyword.get(opts, :app, :unknown)

    Enum.each(scenarios, fn scenario ->
      stats = scenario.run_time_data.statistics

      Store.store_benchmark_results(scenario.name, %{
        ips: stats.ips || 0,
        average_ms: (stats.average || 0) / 1_000,
        median_ms: (stats.median || 0) / 1_000,
        memory_kb: memory_kb(scenario),
        samples: stats.sample_size || 0,
        app: app,
        std_dev: stats.std_dev || 0,
        std_dev_ratio: stats.std_dev_ratio || 0,
        minimum: stats.minimum || 0,
        maximum: stats.maximum || 0
      })
    end)

    suite
  end

  # DOCS:NO_DOCTEST_OK - Benchee.Suite struct not constructible in doctest
  @doc """
  Writes formatted results. For this formatter, the work is done in `format/2`.
  Returns the suite unchanged.
  """
  @spec write(Benchee.Suite.t(), keyword()) :: Benchee.Suite.t()
  def write(suite, _opts \\ []) do
    suite
  end

  defp memory_kb(%{memory_usage_data: %{statistics: %{average: avg}}}) when is_number(avg) do
    avg / 1024
  end

  defp memory_kb(_), do: 0
end
