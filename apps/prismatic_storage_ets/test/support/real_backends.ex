defmodule PrismaticStorageEts.Test.RealBackends do
  @moduledoc """
  Real backend test infrastructure for ETS storage adapter integration testing.

  This module provides setup and teardown functionality for real ETS backends
  used in integration tests.

  ## Usage

      # In test setup
      {:ok, connection_params} = RealBackends.setup_ets()

      # Create adapter with real ETS table
      adapter = PrismaticStorageEts.new(connection_params)

      # In test teardown
      RealBackends.cleanup_all()
  """

  require Logger

  @doc """
  Sets up an ETS table for adapter testing.

  Returns connection parameters for creating a PrismaticStorageEts adapter.

  ## Examples

      {:ok, connection_params} = RealBackends.setup_ets()
      adapter = PrismaticStorageEts.new(connection_params)

  """
  @spec setup_ets() :: {:ok, keyword()}
  def setup_ets do
    Logger.info("[RealBackends] Setting up ETS backend...")

    # ETS is always available in the Erlang VM
    table_name = :"test_ets_#{System.unique_integer([:positive])}"

    connection_params = [
      table_name: table_name,
      table_type: :set,
      table_protection: :public,
      max_size: 100_000,
      default_ttl: :timer.hours(1),
      cleanup_interval: :timer.minutes(1),
      write_concurrency: true,
      read_concurrency: true
    ]

    Logger.info("[RealBackends] ETS backend ready with table: #{table_name}")
    {:ok, connection_params}
  end

  @doc """
  Cleans up all test backend resources.
  """
  @spec cleanup_all() :: :ok
  def cleanup_all do
    Logger.info("[RealBackends] Cleaning up ETS test backends...")
    :ok
  end

  @doc """
  Checks if ETS backend is available.
  ETS is always available in Erlang/Elixir.
  """
  @spec ets_available?() :: boolean()
  def ets_available? do
    true
  end
end
