defmodule PrismaticAlgorithms.Backend.NxOnly do
  @moduledoc """
  Pure Nx backend implementation.
  """

  @behaviour PrismaticAlgorithms.Backend.Behaviour

  @impl true
  def tensor(data) do
    Nx.tensor(data)
  end

  @impl true
  def matmul(a, b) do
    Nx.dot(a, b)
  end

  @impl true
  def svd(matrix) do
    Nx.LinAlg.svd(matrix)
  end

  @impl true
  def compile do
    # No-op for pure Nx backend
    :ok
  end
end
