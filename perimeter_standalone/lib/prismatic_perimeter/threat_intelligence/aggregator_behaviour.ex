defmodule PrismaticPerimeterWeb.ThreatIntelligence.AggregatorBehaviour do
  @moduledoc """
  Behaviour for Threat Intelligence Aggregator.

  Defines the callback interface for threat intelligence aggregation operations,
  enabling mockable testing with Mox.
  """

  @type domain :: String.t()
  @type opts :: keyword()
  @type intel_result :: map()
  @type ioc_type :: :ip | :domain | :url | :hash | :email
  @type ioc_value :: String.t()

  @doc """
  Queries threat intelligence for a domain.
  """
  @callback query(domain, opts) :: {:ok, intel_result} | {:error, term()}

  @doc """
  Queries threat intelligence for a specific IOC.
  """
  @callback query_ioc(ioc_type, ioc_value, opts) :: {:ok, intel_result} | {:error, term()}

  @doc """
  Lists available threat intelligence sources.
  """
  @callback list_sources() :: {:ok, [atom()]}
end
