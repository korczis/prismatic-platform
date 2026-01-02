defmodule PrismaticLean.Commands do
  @moduledoc """
  This module provides functions for handling `/lean` commands.
  """

  alias PrismaticLean.Runner

  @doc """
  Runs a string of Lean 4 code.
  """
  @spec run_lean_code(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Runs lean code given code.

iex> PrismaticLean.Commands.run_lean_code(arg_1)
    result

iex> PrismaticLean.Commands.run_lean_code(arg_2)
    result

iex> PrismaticLean.Commands.run_lean_code(arg_3)
    result
  """
  def run_lean_code(code) do
    Runner.run(code)
  end
end
