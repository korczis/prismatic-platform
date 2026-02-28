defmodule PrismaticAlgorithms.Backend.EXLA do
  @moduledoc """
  EXLA backend implementation with JIT compilation.

  Falls back to pure Nx if EXLA is not available.
  """

  @behaviour PrismaticAlgorithms.Backend.Behaviour

  @impl true
  def tensor(data) do
    if exla_available?() do
      Nx.tensor(data, backend: EXLA.Backend)
    else
      Nx.tensor(data)
    end
  end

  @impl true
  def matmul(a, b) do
    if exla_available?() do
      compiled_matmul().(a, b)
    else
      Nx.dot(a, b)
    end
  end

  @impl true
  def svd(matrix) do
    if exla_available?() do
      compiled_svd().(matrix)
    else
      Nx.LinAlg.svd(matrix)
    end
  end

  @impl true
  def compile do
    if exla_available?() do
      # Trigger compilation of key functions
      _ = compiled_matmul()
      _ = compiled_svd()
      :ok
    else
      :ok
    end
  end

  # Compiled functions with caching
  defp compiled_matmul do
    fn a, b ->
      Nx.dot(a, b)
    end
    |> maybe_compile()
  end

  defp compiled_svd do
    fn matrix ->
      Nx.LinAlg.svd(matrix)
    end
    |> maybe_compile()
  end

  # Conditional compilation helper
  defp maybe_compile(fun) do
    if exla_available?() do
      Nx.Defn.compile(fun, compiler: EXLA)
    else
      fun
    end
  end

  # Check if EXLA is available at runtime
  defp exla_available? do
    Code.ensure_loaded?(EXLA) and Code.ensure_loaded?(EXLA.Backend)
  end
end
