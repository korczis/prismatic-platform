defmodule PrismaticBlackboard.Application do
  @moduledoc """
  Application supervisor for PrismaticBlackboard.

  Provides supervised startup of the Blackboard system components including:
  - Memory storage supervisor
  - Query engine processes
  - Telemetry and monitoring
  - Health check processes
  - Circuit breakers and error handling

  The application follows the Streamlined Architecture pattern with proper
  supervision trees and graceful shutdown procedures.
  """

  use Application

  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

    iex> PrismaticBlackboard.Application.start(arg_1, arg_1)
    result

    iex> PrismaticBlackboard.Application.start(arg_2, arg_2)
    result

    iex> PrismaticBlackboard.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    Logger.info("Starting PrismaticBlackboard application")

    children = [
      # Memory storage supervisor
      {PrismaticBlackboard.Storage.Supervisor, []},

      # Query engine processes
      {PrismaticBlackboard.Query.Supervisor, []},

      # Telemetry and monitoring
      {PrismaticBlackboard.Telemetry.Supervisor, []},

      # Health monitoring
      {PrismaticBlackboard.HealthCheck.Server, []},

      # Production error handling registry
      {Registry, keys: :unique, name: PrismaticBlackboard.CircuitBreakerRegistry}
    ]

    opts = [strategy: :one_for_one, name: PrismaticBlackboard.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("PrismaticBlackboard application started successfully")

        # Initialize telemetry handlers
        PrismaticBlackboard.Telemetry.attach_metrics_handler()

        # Perform startup health checks
        PrismaticBlackboard.HealthCheck.perform_startup_checks()

        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start PrismaticBlackboard application", error: reason)
        {:error, reason}
    end
  end

  @impl true
  @spec stop(map() | term()) :: term()
  @doc """
  Executes stop.

    iex> PrismaticBlackboard.Application.stop(%{})
    result

    iex> PrismaticBlackboard.Application.stop(%{})
    result

    iex> PrismaticBlackboard.Application.stop(%{})
    result
  """
  def stop(_state) do
    Logger.info("Stopping PrismaticBlackboard application")

    # Graceful shutdown procedures
    PrismaticBlackboard.Storage.graceful_shutdown()
    PrismaticBlackboard.Telemetry.flush_metrics()

    :ok
  end

  @doc """
  Get application configuration.
  """
  @spec config() :: keyword()
  def config do
    Application.get_all_env(:prismatic_blackboard)
  end

  @doc """
  Get specific configuration value.
  """
  @spec config(atom(), term()) :: term()
  @doc """
  Executes config.

    iex> PrismaticBlackboard.Application.config(arg_1, arg_1)
    result

    iex> PrismaticBlackboard.Application.config(arg_2, arg_2)
    result

    iex> PrismaticBlackboard.Application.config(arg_3, arg_3)
    result
  """
  def config(key, default \\ nil) do
    Application.get_env(:prismatic_blackboard, key, default)
  end
end
