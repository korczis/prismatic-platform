defmodule PrismaticLean.Commands do
  @moduledoc """
  This module provides functions for handling `/lean` commands.
  """

  alias PrismaticLean.Runner

  @doc """
  Runs a string of Lean 4 code.
  """
  def run_lean_code(code) do
    Runner.run(code)
  end
end
