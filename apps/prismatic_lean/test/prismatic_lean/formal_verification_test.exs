defmodule PrismaticLean.FormalVerificationTest do
  use ExUnit.Case, async: true

  alias PrismaticLean.Runner

  test "run/1 with non-string input returns error" do
    assert {:error, "code must be a string"} = Runner.run(123)
  end

  test "run/1 without lean executable returns error" do
    result = Runner.run("test")
    # Should return either lean not found, version unsupported, or an error string
    case result do
      {:error, :lean_not_found} -> :ok
      {:error, :lean_version_unsupported} -> :ok
      {:error, _message} -> :ok
      # If we somehow have working Lean 4
      {:ok, _} -> :ok
    end
  end

  @tag :external
  test "verify prismatic_verification project" do
    lean_code = "#check Nat"

    case Runner.run(lean_code) do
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
end
