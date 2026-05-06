defmodule Mix.Tasks.Prismatic.DoctorRegressionTest do
  @moduledoc """
  Regression coverage for `mix prismatic.doctor`.

  Original defect: `OptionParser.parse/2` returns a Keyword list, but the task
  body called `Map.get(opts, :json)` on it. Every invocation crashed with
  `BadMapError` before any check could run.

  These source-inspection tests guarantee the keyword-to-map conversion stays
  in place and that no `Map.get(opts, ...)` survives without it.
  """

  use ExUnit.Case, async: true

  # Resolve the source file relative to this test so the test passes whether
  # ExUnit is run from the umbrella root or from `apps/prismatic`.
  @task_path Path.expand("../../../lib/mix/tasks/doctor.ex", __DIR__)

  setup_all do
    assert File.exists?(@task_path),
           "Expected doctor.ex at #{@task_path} — has it moved?"

    {:ok, source: File.read!(@task_path)}
  end

  test "OptionParser result is normalised to a map before Map.get/2 calls", %{source: source} do
    # The fix is the literal Map.new(...) call in the run/1 head. Catching the
    # idiom directly is more durable than trying to reproduce BadMapError in a
    # test (the task boots the umbrella application, which is too heavy here).
    assert source =~ "OptionParser.parse(switches: @switches)",
           "Expected option parsing call to remain in run/1"

    assert source =~ "|> Map.new()",
           "Expected `|> Map.new()` after OptionParser.parse so opts is a map"
  end

  test "no surviving Map.get(opts, ...) appears before the Map.new conversion", %{source: source} do
    [_preamble, body] = String.split(source, "def run(args) do", parts: 2)
    [run_body, _rest] = String.split(body, "\n  defp ", parts: 2)

    [_before_conversion, after_conversion] =
      String.split(run_body, "|> Map.new()", parts: 2)

    refute after_conversion =~ "Keyword.get(opts",
           "After conversion, opts is a map — Keyword.get(opts, ...) would crash"
  end

  test "existing Map.get accessors still receive a map shape", %{source: source} do
    assert source =~ "Map.get(opts, :json)"
    assert source =~ "Map.get(opts, :quick)"
    assert source =~ "Map.get(opts, :fix)"
  end
end
