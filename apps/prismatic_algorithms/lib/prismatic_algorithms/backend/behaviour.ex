defmodule PrismaticAlgorithms.Backend.Behaviour do
  @moduledoc """
  Behaviour for computational backends.
  """

  @doc """
  Create a tensor using the backend.
  """
  @callback tensor(Nx.Container.t()) :: Nx.t()

  @doc """
  Perform matrix multiplication.
  """
  @callback matmul(Nx.t(), Nx.t()) :: Nx.t()

  @doc """
  Perform singular value decomposition.
  """
  @callback svd(Nx.t()) :: {Nx.t(), Nx.t(), Nx.t()}

  @doc """
  Compile algorithms if supported by the backend.
  """
  @callback compile() :: :ok

  @optional_callbacks compile: 0
end
