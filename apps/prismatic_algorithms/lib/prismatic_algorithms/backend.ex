defmodule PrismaticAlgorithms.Backend do
  @moduledoc """
  Backend management for computational kernels.

  Supports both pure Nx operations and optional EXLA compilation for performance.
  """

  @typedoc "Available computational backends"
  @type backend :: :nx_only | :exla

  @doc """
  Set the current backend.
  """
  @spec set(backend()) :: :ok
  def set(backend) when backend in [:nx_only, :exla] do
    :persistent_term.put(__MODULE__, backend)
  end

  @doc """
  Get the current backend.
  """
  @spec get() :: backend()
  def get do
    :persistent_term.get(__MODULE__, :nx_only)
  end

  @doc """
  Compile algorithms for the current backend if supported.
  """
  @spec compile() :: :ok
  def compile do
    case get() do
      :nx_only -> :ok
      :exla -> impl_module().compile()
    end
  end

  @doc """
  Get the implementation module for the current backend.
  """
  @spec impl_module() :: module()
  def impl_module do
    case get() do
      :nx_only -> PrismaticAlgorithms.Backend.NxOnly
      :exla -> PrismaticAlgorithms.Backend.EXLA
    end
  end

  # Delegation functions for common operations

  @doc "Create a tensor with the current backend"
  @spec tensor(Nx.Container.t()) :: Nx.t()
  def tensor(data), do: impl_module().tensor(data)

  @doc "Matrix multiplication with current backend"
  @spec matmul(Nx.t(), Nx.t()) :: Nx.t()
  def matmul(a, b), do: impl_module().matmul(a, b)

  @doc "Singular value decomposition with current backend"
  @spec svd(Nx.t()) :: {Nx.t(), Nx.t(), Nx.t()}
  def svd(matrix), do: impl_module().svd(matrix)
end
