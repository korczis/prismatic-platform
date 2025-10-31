defmodule PrismaticWeb.BiologicalDebugTest do
  @moduledoc """
  Debug test to verify biological systems are available during test execution.
  """

  use ExUnit.Case, async: false

  test "biological systems GenServers are available" do
    IO.puts("\n=== Debug: Checking GenServer availability ===")

    nutrient_pid = Process.whereis(PrismaticClaude.NutrientFlow)
    energy_pid = Process.whereis(PrismaticClaude.Energy)
    symbiosis_pid = Process.whereis(PrismaticClaude.Symbiosis)

    IO.puts("NutrientFlow PID: #{inspect(nutrient_pid)}")
    IO.puts("Energy PID: #{inspect(energy_pid)}")
    IO.puts("Symbiosis PID: #{inspect(symbiosis_pid)}")

    assert nutrient_pid != nil, "NutrientFlow should be running"
    assert energy_pid != nil, "Energy should be running"
    assert symbiosis_pid != nil, "Symbiosis should be running"

    IO.puts("\n=== Trying to call reset_state on NutrientFlow ===")

    try do
      result = PrismaticClaude.NutrientFlow.reset_state()
      IO.puts("reset_state result: #{inspect(result)}")
      assert result == :ok
    rescue
      e ->
        IO.puts("reset_state failed: #{inspect(e)}")
        reraise e, __STACKTRACE__
    end
  end
end
