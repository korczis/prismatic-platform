defmodule Prismatic.Singularity.TestRunnerTest do
  @moduledoc """
  Tests for the canonical bounded command runner. Uses a per-test Task.Supervisor and pure-BEAM
  commands (no real subprocess) to exercise the normal, crash, timeout, and unexpected-result
  paths deterministically.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Singularity.TestRunner

  setup do
    supervisor = start_supervised!(Task.Supervisor)
    %{sup: supervisor}
  end

  test "returns a normal {output, exit_code} result", %{sup: sup} do
    assert {"ok output", 0} = TestRunner.run(fn -> {"ok output", 0} end, supervisor: sup)
  end

  test "passes through a non-zero exit code", %{sup: sup} do
    assert {"boom", 2} = TestRunner.run(fn -> {"boom", 2} end, supervisor: sup)
  end

  test "isolates a crashing command into a fail result (no propagation)", %{sup: sup} do
    assert {output, 1} = TestRunner.run(fn -> raise "kaboom" end, supervisor: sup)
    assert output =~ "crashed"
  end

  test "isolates a raised ArgumentError (any exception kind, not just Runtime/Erlang)", %{
    sup: sup
  } do
    assert {output, 1} =
             TestRunner.run(fn -> String.to_integer("not a number") end, supervisor: sup)

    assert output =~ "crashed"
  end

  test "bounds a hanging command by timeout", %{sup: sup} do
    assert {output, 1} =
             TestRunner.run(fn -> Process.sleep(2_000) end, supervisor: sup, timeout_ms: 20)

    assert output =~ "timed out"
  end

  test "reports a runner that returns a non-tuple as a fail result", %{sup: sup} do
    assert {output, 1} = TestRunner.run(fn -> :weird end, supervisor: sup)
    assert output =~ "unexpected"
  end
end
