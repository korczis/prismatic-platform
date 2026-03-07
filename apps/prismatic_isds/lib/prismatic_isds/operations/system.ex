defmodule PrismaticIsds.Operations.System do
  @moduledoc "System operations (connectivity test)."

  alias PrismaticIsds.Config
  alias PrismaticIsds.Soap.Client

  @doc """
  Sends a DummyOperation to test connectivity and authentication.
  Returns :ok on success or {:error, reason} on failure.
  """
  @spec dummy_operation() :: :ok | {:error, term()}
  def dummy_operation do
    case Client.call_empty(Config.operations_url(), "DummyOperation") do
      {:ok, _doc} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
