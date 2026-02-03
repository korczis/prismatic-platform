defmodule PrismaticPerimeterWeb.AttackSurface.MonitorBehaviour do
  @moduledoc """
  Behaviour for Attack Surface Monitor.

  Defines the callback interface for attack surface monitoring operations,
  enabling mockable testing with Mox.
  """

  @type domain :: String.t()
  @type opts :: keyword()
  @type surface :: map()
  @type monitor_id :: String.t()
  @type status :: map()

  @doc """
  Starts monitoring for a domain.
  """
  @callback start(domain, opts) :: {:ok, monitor_id} | {:error, term()}

  @doc """
  Stops monitoring for a domain.
  """
  @callback stop(monitor_id) :: :ok | {:error, term()}

  @doc """
  Gets monitoring status.
  """
  @callback status(monitor_id) :: {:ok, status} | {:error, term()}

  @doc """
  Discovers attack surface for a domain.
  """
  @callback discover(domain, opts) :: {:ok, surface} | {:error, term()}

  @doc """
  Gets current attack surface for a monitored domain.
  """
  @callback get_current(domain) :: {:ok, surface} | {:error, term()}
end
