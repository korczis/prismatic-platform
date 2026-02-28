defmodule PrismaticKernel do
  @moduledoc """
  PrismaticKernel provides self-healing capabilities for the Prismatic Platform.

  The kernel monitors system health, detects issues, and can automatically apply fixes
  based on configured operational modes. It integrates with the existing Prismatic
  platform infrastructure to provide comprehensive system maintenance.

  ## Core Components

  - **Health Monitor**: Continuous system health monitoring and diagnostics
  - **Operation Manager**: Orchestrates kernel operations and maintains state
  - **Decision Engine**: Determines appropriate actions based on detected issues
  - **Fix Generator**: Creates solutions for identified problems
  - **Rollback Manager**: Manages system rollback points and recovery

  ## Operational Modes

  - **AUTO**: Automatically detect and fix issues without human intervention
  - **ASSIST**: Generate fixes but require human approval before application
  - **DRIVE**: User-guided fix selection and application

  ## Usage

      # Start a health check
      PrismaticKernel.Health.Monitor.run_health_check()

      # Get current system status
      PrismaticKernel.Health.Monitor.get_status()

      # Trigger kernel operation
      PrismaticKernel.Operations.Manager.start_operation(:health_check)

  ## Configuration

  The kernel can be configured in your application config:

      config :prismatic_kernel,
        mode: :assist,  # :auto, :assist, or :drive
        health_check_interval: 60_000,  # milliseconds
        auto_fix_enabled: false,
        rollback_enabled: true

  """

  @doc """
  Returns the current operational mode of the kernel.
  """
  @spec mode() :: :auto | :assist | :drive
  def mode do
    Application.get_env(:prismatic_kernel, :mode, :assist)
  end

  @doc """
  Returns the health check interval in milliseconds.
  """
  @spec health_check_interval() :: pos_integer()
  def health_check_interval do
    Application.get_env(:prismatic_kernel, :health_check_interval, 60_000)
  end

  @doc """
  Returns whether auto-fix is enabled.
  """
  @spec auto_fix_enabled?() :: boolean()
  def auto_fix_enabled? do
    Application.get_env(:prismatic_kernel, :auto_fix_enabled, false)
  end

  @doc """
  Returns whether rollback is enabled.
  """
  @spec rollback_enabled?() :: boolean()
  def rollback_enabled? do
    Application.get_env(:prismatic_kernel, :rollback_enabled, true)
  end

  @doc """
  Returns the process registry for the kernel.
  """
  @spec registry() :: Registry.registry()
  def registry, do: PrismaticKernel.Application.registry()

  @doc """
  Returns the PubSub server for real-time updates.
  """
  @spec pubsub() :: atom()
  def pubsub, do: PrismaticKernel.Application.pubsub()

  @doc """
  Returns the ETS cache for kernel state.
  """
  @spec cache() :: atom()
  def cache, do: PrismaticKernel.Application.cache()
end
