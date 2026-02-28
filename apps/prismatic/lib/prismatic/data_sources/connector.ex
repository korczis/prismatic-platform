defmodule Prismatic.DataSources.Connector do
  @moduledoc """
  Generic data source connector behaviour for pluggable intelligence gathering.

  Connectors are plugins that fetch data from various sources (APIs, websites, databases).
  New connectors can be added without modifying core code.

  ## Examples

      defmodule MyCustomConnector do
        @behaviour Prismatic.DataSources.Connector

        @impl true
        @spec fetch(term(), term()) :: term()
        def fetch(target, config) do
          # Custom fetching logic
          {:ok, %{data: "..."}}
        end

        @impl true
        @spec validate_config(term()) :: :ok | {:error, term()}
        def validate_config(config) do
          # Validate connector-specific config
          :ok
        end
      end

  ## Built-in Connectors

  - `CzechJusticeConnector` - justice.cz registry
  - `CzechMediaConnector` - Czech media monitoring
  - `LinkedInConnector` - LinkedIn company intelligence
  - `CompaniesHouseConnector` - UK Companies House
  - `EUSanctionsConnector` - EU sanctions lists
  """

  @type target :: map()
  @type config :: map()
  @type fetch_result :: {:ok, map()} | {:error, term()}

  @doc """
  Fetch data from source for given target.

  ## Parameters

    - `target` - Target information (e.g., %{name: "Company", ico: "12345"})
    - `config` - Connector-specific configuration

  ## Returns

    - `{:ok, data}` - Successfully fetched data
    - `{:error, reason}` - Fetch failed
  """
  @callback fetch(target, config) :: fetch_result()

  @doc """
  Validate connector configuration.

  ## Parameters

    - `config` - Connector configuration to validate

  ## Returns

    - `:ok` - Configuration is valid
    - `{:error, reason}` - Configuration is invalid
  """
  @callback validate_config(config) :: :ok | {:error, term()}

  @doc """
  Get connector metadata (name, description, required config fields).
  """
  @callback metadata() :: %{
              name: String.t(),
              description: String.t(),
              required_config: [String.t()],
              optional_config: [String.t()],
              supported_targets: [String.t()]
            }

  @optional_callbacks metadata: 0
end
