defmodule PrismaticLean.Commands do
  @moduledoc """
  This module provides functions for handling `/lean` commands.
  """

  alias PrismaticLean.Runner

  @doc """
  Runs a string of Lean 4 code.

  ## Examples

      iex> PrismaticLean.Commands.run_lean_code("#check Nat")
      {:ok, _result}

  """
  @spec run_lean_code(String.t()) ::
          {:ok, String.t()} | {:error, String.t() | :lean_not_found | :lean_version_unsupported}
  def run_lean_code(code) when is_binary(code) do
    Runner.run(code)
  end

  def run_lean_code(_code) do
    {:error, "code must be a string"}
  end
end
