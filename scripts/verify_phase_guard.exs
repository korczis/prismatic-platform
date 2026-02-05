#!/usr/bin/env elixir

# Simple script to verify PhaseGuard functionality

IO.puts("=================================")
IO.puts("Phase Guard System Verification")
IO.puts("=================================\n")

# Load the PhaseGuard module
Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/phase_guard.ex")

alias PrismaticPerimeterWeb.PhaseGuard

# Test 1: Default configuration (Phase 1 only)
IO.puts("Test 1: Default configuration")
Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1])
IO.puts("  Enabled phases: #{inspect(PhaseGuard.enabled_phases())}")
IO.puts("  Phase 1 enabled? #{PhaseGuard.phase_enabled?(1)}")
IO.puts("  Phase 2 enabled? #{PhaseGuard.phase_enabled?(2)}")
IO.puts("  Status: #{if PhaseGuard.phase_enabled?(1) and not PhaseGuard.phase_enabled?(2), do: "✅ PASS", else: "❌ FAIL"}\n")

# Test 2: Progressive enablement
IO.puts("Test 2: Progressive enablement (1, 2, 3)")
Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2, 3])
IO.puts("  Enabled phases: #{inspect(PhaseGuard.enabled_phases())}")
IO.puts("  Can proceed to Phase 3? #{PhaseGuard.can_proceed_to?(3)}")
IO.puts("  Status: #{if PhaseGuard.can_proceed_to?(3), do: "✅ PASS", else: "❌ FAIL"}\n")

# Test 3: Invalid configuration detection
IO.puts("Test 3: Invalid configuration detection")
Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 3, 5])  # Missing Phase 2, 4
result = PhaseGuard.validate_configuration()
IO.puts("  Configuration: #{inspect([1, 3, 5])}")
IO.puts("  Validation result: #{inspect(result)}")
IO.puts("  Status: #{if elem(result, 0) == :error, do: "✅ PASS (correctly detected gap)", else: "❌ FAIL"}\n")

# Test 4: Guard function execution
IO.puts("Test 4: Guard function execution")
Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1, 2])
result = PhaseGuard.guard(2, fn -> {:ok, "executed"} end)
IO.puts("  Phase 2 enabled, guard result: #{inspect(result)}")
result2 = PhaseGuard.guard(3, fn -> {:ok, "should not execute"} end)
IO.puts("  Phase 3 disabled, guard result: #{inspect(result2)}")
IO.puts("  Status: #{if result == {:ok, "executed"} and result2 == {:error, :phase_disabled}, do: "✅ PASS", else: "❌ FAIL"}\n")

# Test 5: Status report
IO.puts("Test 5: Status report")
Application.put_env(:prismatic_perimeter_web, :enabled_phases, [1])
status = PhaseGuard.status()
IO.puts("  Canonical mode (Phase 1 only)? #{status.configuration.canonical}")
IO.puts("  Progressive? #{status.configuration.progressive}")
IO.puts("  Status: #{if status.configuration.canonical, do: "✅ PASS", else: "❌ FAIL"}\n")

IO.puts("=================================")
IO.puts("Phase Guard Verification Complete")
IO.puts("=================================")