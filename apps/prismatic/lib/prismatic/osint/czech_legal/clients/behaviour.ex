defmodule Prismatic.OSINT.CzechLegal.Clients.Behaviour do
  @moduledoc """
  Behaviour definition for Czech legal OSINT API clients.

  All clients should implement the `health_check/0` callback to allow
  monitoring of service availability.

  ## Callbacks

  - `health_check/0` - Check if the external service is responding

  ## Optional Callbacks

  Clients may implement additional domain-specific functions beyond
  the required callbacks.

  ## Examples

      defmodule MyClient do
        @behaviour Prismatic.OSINT.CzechLegal.Clients.Behaviour

        @impl true
        @spec health_check() :: term()
        def health_check do
          # Implementation
          {:ok, :healthy}
        end
      end
  """

  @doc """
  Check if the external service is responding and healthy.

  Returns `{:ok, :healthy}` if the service is available and responding,
  or `{:error, reason}` if there's an issue.

  ## Example

      # Your client module implements this callback:
      # MyClient.health_check()
      # => {:ok, :healthy}
      # or
      # => {:error, :timeout}
  """
  @callback health_check() :: {:ok, :healthy} | {:error, term()}
end
