defmodule AiDrift.Application do
  @moduledoc """
  OTP Application for AI Drift Calibrated Decision Layer.

  Starts a minimal supervision tree. The core pipeline is stateless
  and does not require any running processes. The application entry
  point exists for OTP compliance and optional future ETS caching.
  """

  use Application

  # Capture Mix.env() at compile time - Mix is unavailable in releases
  @compile_env Mix.env()

  @impl true
  @spec start(Application.start_type(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    children = []

    # Add database repository if configured
    children = if repo_configured?() do
      [AiDrift.Repo | children]
    else
      children
    end

    # Add production system if enabled
    children = if production_enabled?() do
      [AiDrift.Production | children]
    else
      children
    end

    # Add HR Decision Monitor if HR features enabled
    children = if hr_monitoring_enabled?() do
      [AiDrift.HrDecisionMonitor | children]
    else
      children
    end

    opts = [strategy: :one_for_one, name: AiDrift.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @spec repo_configured?() :: boolean()
  defp repo_configured? do
    config = Application.get_env(:ai_drift, AiDrift.Repo, [])
    Keyword.has_key?(config, :database) or Keyword.has_key?(config, :url)
  end

  @spec production_enabled?() :: boolean()
  defp production_enabled? do
    Application.get_env(:ai_drift, :enable_production, false)
  end

  @spec hr_monitoring_enabled?() :: boolean()
  defp hr_monitoring_enabled? do
    # Don't enable in test environment by default due to PubSub dependencies
    default_value = if @compile_env == :test, do: false, else: true
    Application.get_env(:ai_drift, :enable_hr_monitoring, default_value)
  end
end
