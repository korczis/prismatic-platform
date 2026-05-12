defmodule Mix.Tasks.Prismatic.Mcp.DoctorTest do
  @moduledoc """
  Tests for the `mix prismatic.mcp.doctor` diagnostic task. The task is
  expected to run end-to-end without crashing in any environment and to
  emit a JSON envelope when `--json` is provided.
  """

  use ExUnit.Case, async: false

  alias Mix.Tasks.Prismatic.Mcp.Doctor

  describe "module surface" do
    test "Mix.Task is implemented" do
      assert Code.ensure_loaded?(Doctor)
      assert function_exported?(Doctor, :run, 1)
    end

    test "exposes a non-empty @shortdoc" do
      shortdoc = Doctor.__info__(:attributes)[:shortdoc]
      assert is_list(shortdoc) and shortdoc != []
    end
  end

  describe "run/1 (smoke)" do
    test "human-mode run does not raise and produces output" do
      output =
        ExUnit.CaptureIO.capture_io(fn ->
          # The task may signal failure via exit({:shutdown, 1}); we only
          # care that it does not raise an uncaught exception.
          try do
            Doctor.run([])
          catch
            :exit, {:shutdown, 1} -> :ok
          end
        end)

      assert output =~ "Prismatic MCP Doctor"
    end

    test "--json run emits a JSON envelope with :checks and :fail_count" do
      output =
        ExUnit.CaptureIO.capture_io(fn ->
          try do
            Doctor.run(["--json"])
          catch
            :exit, {:shutdown, 1} -> :ok
          end
        end)

      assert {:ok, decoded} = Jason.decode(output)
      assert is_list(decoded["checks"])
      assert is_integer(decoded["fail_count"])
    end
  end
end
