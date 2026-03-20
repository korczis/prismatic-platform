# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.DashboardAPI do
  @moduledoc """
  Public API for accessing the MVP Dashboard functionality.
  Provides simple interfaces for dashboard generation and export.
  """

  alias PrismaticPerimeterWeb.Dashboard.MVPDashboard

  @doc """
  Generates a complete dashboard for the specified domain.

  ## Examples

      iex> PrismaticPerimeterWeb.DashboardAPI.get_dashboard("example.com")
      {:ok, %{summary: %{...}, attack_surface: %{...}, ...}}

  ## Options

    * `:depth` - Discovery depth (:shallow, :standard, :deep)
    * `:format` - Export format (:map, :json, :pdf, :csv)
    * `:cache` - Use cached data if available (default: true)
  """
  @spec get_dashboard(String.t(), Keyword.t()) :: {:ok, map()} | {:error, term()}
  def get_dashboard(domain, opts \\ []) do
    format = Keyword.get(opts, :format, :map)

    with {:ok, dashboard} <- MVPDashboard.generate_dashboard(domain, opts) do
      case format do
        :map -> {:ok, dashboard}
        :json -> MVPDashboard.export_dashboard(dashboard, :json)
        :pdf -> MVPDashboard.export_dashboard(dashboard, :pdf)
        :csv -> MVPDashboard.export_dashboard(dashboard, :csv)
        _ -> {:error, :invalid_format}
      end
    end
  end

  @doc """
  Gets a real-time snapshot of critical metrics.

  ## Examples

      iex> PrismaticPerimeterWeb.DashboardAPI.get_snapshot("example.com")
      {:ok, %{timestamp: ~U[...], critical_metrics: %{...}}}
  """
  @spec get_snapshot(String.t()) :: {:ok, map()} | {:error, term()}
  def get_snapshot(domain) do
    MVPDashboard.real_time_snapshot(domain)
  end

  @doc """
  Gets just the summary metrics for quick display.

  ## Examples

      iex> PrismaticPerimeterWeb.DashboardAPI.get_summary("example.com")
      {:ok, %{
        total_assets: 42,
        critical_risks: 3,
        security_grade: :B,
        compliance_score: 78.5,
        active_threats: 2,
        monitored_domains: 5
      }}
  """
  @spec get_summary(String.t()) :: {:ok, map()} | {:error, term()}
  def get_summary(domain) do
    with {:ok, dashboard} <- MVPDashboard.generate_dashboard(domain, depth: :shallow) do
      {:ok, dashboard.summary}
    end
  end

  @doc """
  Gets prioritized recommendations for the domain.

  ## Examples

      iex> PrismaticPerimeterWeb.DashboardAPI.get_recommendations("example.com")
      {:ok, [
        %{priority: :critical, title: "Address Critical Risks", ...},
        %{priority: :high, title: "NIS2 Compliance Gap", ...}
      ]}
  """
  @spec get_recommendations(String.t(), Keyword.t()) :: {:ok, list(map())} | {:error, term()}
  def get_recommendations(domain, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)

    with {:ok, dashboard} <- MVPDashboard.generate_dashboard(domain, opts) do
      recommendations = Enum.take(dashboard.recommendations, limit)
      {:ok, recommendations}
    end
  end

  @doc """
  Exports a full dashboard report in the specified format.

  ## Examples

      # JSON export
      {:ok, json} = PrismaticPerimeterWeb.DashboardAPI.export("example.com", :json) # REAL:DOCTEST_OK - documentation/test example

      # PDF report
      {:ok, pdf_binary} = PrismaticPerimeterWeb.DashboardAPI.export("example.com", :pdf) # REAL:DOCTEST_OK - documentation/test example

      # CSV metrics
      {:ok, csv_text} = PrismaticPerimeterWeb.DashboardAPI.export("example.com", :csv) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec export(String.t(), :json | :pdf | :csv, Keyword.t()) :: {:ok, binary()} | {:error, term()}
  def export(domain, format, opts \\ []) do
    with {:ok, dashboard} <- MVPDashboard.generate_dashboard(domain, opts) do
      MVPDashboard.export_dashboard(dashboard, format)
    end
  end
end
