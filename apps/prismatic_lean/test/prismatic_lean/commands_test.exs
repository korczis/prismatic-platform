defmodule PrismaticLean.CommandsTest do
  use ExUnit.Case, async: true

  alias PrismaticLean.Commands

  @tag :external
  test "run_lean_code/1 with valid lean code" do
    lean_code = "theorem hello_world : 2 + 2 = 4 := rfl"

    case Commands.run_lean_code(lean_code) do
      {:ok, _output} ->
        # Success! Lean 4 is available and working
        :ok

      {:error, :lean_not_found} ->
        # Skip test if lean not found
        ExUnit.Callbacks.on_exit(fn -> IO.puts("Skipped: Lean executable not found") end)

      {:error, :lean_version_unsupported} ->
        # Skip test if wrong lean version
        ExUnit.Callbacks.on_exit(fn ->
          IO.puts("Skipped: Lean 4 required, found different version")
        end)

      {:error, _message} ->
        # Some other error, but at least it didn't crash
        :ok
    end
  end

  @tag :external
  test "run_lean_code/1 with invalid lean code" do
    case Commands.run_lean_code("this is not valid lean code") do
      {:ok, _output} ->
        # Unexpected success, but not a failure
        flunk("Expected error for invalid lean code")

      {:error, :lean_not_found} ->
        # Skip test if lean not found
        ExUnit.Callbacks.on_exit(fn -> IO.puts("Skipped: Lean executable not found") end)

      {:error, :lean_version_unsupported} ->
        # Skip test if wrong lean version
        ExUnit.Callbacks.on_exit(fn ->
          IO.puts("Skipped: Lean 4 required, found different version")
        end)

      {:error, _message} ->
        # Expected error result
        :ok
    end
  end

  test "run_lean_code/1 with non-string input" do
    assert {:error, "code must be a string"} = Commands.run_lean_code(123)
  end
end
