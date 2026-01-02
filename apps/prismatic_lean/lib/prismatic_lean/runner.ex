defmodule PrismaticLean.Runner do
  @moduledoc """
  A simple runner for executing Lean 4 code.
  """

  @doc """
  Runs a string of Lean 4 code and returns the result.

  ## Examples

      iex> PrismaticLean.Runner.run("theorem hello_world : 2 + 2 = 4 := rfl")
      {:ok, "theorem hello_world : 2 + 2 = 4 := rfl"}

  """
  @spec run(term()) :: term()
  def run(code) do
    lean_path = Path.expand("~/.elan/bin/lean")

    temp_file_path =
      Path.join(
        Path.expand("../../prismatic_verification", __DIR__),
        "PrismaticVerification/Temp.lean"
      )

    File.write!(temp_file_path, code)

    case System.cmd(lean_path, [temp_file_path]) do
      {output, 0} ->
        File.rm!(temp_file_path)
        {:ok, output}

      {error, _exit_code} ->
        File.rm!(temp_file_path)
        {:error, error}
    end
  end
end
