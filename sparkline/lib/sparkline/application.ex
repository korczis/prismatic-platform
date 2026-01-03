defmodule Sparkline.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Build children list conditionally
    base_children = [
      # Core Infrastructure
      SparklineWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:sparkline, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Sparkline.PubSub},

      # Process Registry
      {Registry, keys: :unique, name: Sparkline.Registry},
      {Registry, keys: :duplicate, name: Sparkline.PubSubRegistry},

      # Dynamic Supervisors
      {DynamicSupervisor, strategy: :one_for_one, name: Sparkline.AnalysisSupervisor},
      {DynamicSupervisor, strategy: :one_for_one, name: Sparkline.WorkerSupervisor},

      # Feature Flags & Monitoring (Production Deployment)
      Sparkline.FeatureFlags,
      Sparkline.Telemetry.VisionReporter,

      # Core Services
      Sparkline.Services.HealthCheck,
      Sparkline.Services.Telemetry,

      # Rate Limiter
      Sparkline.Auth.RateLimiter,

      # HTTP Client for Image Ingestion
      {Finch, name: SparklineFinch},

      # Background Jobs
      Sparkline.Jobs.UsageAggregator,
      Sparkline.Jobs.SubscriptionSync,

      # Start to serve requests, typically the last entry
      SparklineWeb.Endpoint
    ]

    # Add Repo only if DATABASE_URL is configured
    children =
      if System.get_env("DATABASE_URL") do
        [Sparkline.Repo | base_children]
      else
        base_children
      end

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Sparkline.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    SparklineWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
