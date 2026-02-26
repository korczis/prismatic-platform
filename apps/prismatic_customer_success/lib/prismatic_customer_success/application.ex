defmodule PrismaticCustomerSuccess.Application do
  @moduledoc """
  The Prismatic Customer Success Application

  Provides comprehensive customer success tracking, analytics, and reporting
  for enterprise customers using the Prismatic Platform.

  ## Supervision Tree

  The application starts the following supervised processes:

  - **MetricsCollector**: Collects real-time customer usage and performance metrics
  - **AnalyticsEngine**: Processes analytics data and calculates KPIs
  - **DashboardServer**: Serves real-time dashboard data and updates
  - **ReportScheduler**: Manages automated report generation and delivery
  - **AlertManager**: Monitors customer health and sends proactive alerts
  - **ROICalculator**: Continuously calculates and updates ROI metrics

  ## Features

  - Real-time customer health monitoring
  - Usage analytics and pattern recognition
  - Performance metrics tracking
  - ROI calculation and reporting
  - Customer satisfaction monitoring
  - Automated success reporting
  - Proactive alerting and notifications

  ## Authority

  OMEGA ALPHA SQUAD - Production Deployment at Scale
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    children = [
      # Database and storage
      PrismaticCustomerSuccess.Repo,

      # Real-time updates
      {Phoenix.PubSub, name: PrismaticCustomerSuccess.PubSub},

      # Task supervisor for background jobs
      {Task.Supervisor, name: PrismaticCustomerSuccess.TaskSupervisor}
    ]

    opts = [strategy: :one_for_one, name: PrismaticCustomerSuccess.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def stop(_state) do
    :ok
  end
end