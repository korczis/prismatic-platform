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
  @spec run_lean_code(term()) :: {:ok, term()} | {:error, term()}
  def run_lean_code(code) do
    Runner.run(code)
  end
end
