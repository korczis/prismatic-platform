defmodule PrismaticVisitorIntelligence.Cache do
  @moduledoc """
  Cache layer for visitor intelligence data.
  Stub implementation - full caching to be implemented in Phase 3.
  """

  @spec get(atom(), String.t()) :: {:ok, any()} | {:error, :not_found}
  def get(_namespace, _key), do: {:error, :not_found}

  @spec put(atom(), String.t(), any(), keyword()) :: :ok
  def put(_namespace, _key, _value, _opts \\ []), do: :ok
end
