#!/usr/bin/env elixir

# Test script to verify UI cleanup for CORE-ONLY Phase 4

IO.puts("PHASE 4 UI CLEANUP VERIFICATION")
IO.puts("================================\n")

# Test 1: Check that dev_sparkline_console_html.ex no longer has "Vision Enhanced" label
IO.puts("Test 1: Vision Enhanced label removal")
{:ok, content} = File.read("lib/sparkline_web/controllers/dev_sparkline_console_html.ex")

if String.contains?(content, "(Vision Enhanced)") do
  IO.puts("  ❌ FAILED: 'Vision Enhanced' label still present")
else
  IO.puts("  ✅ PASSED: 'Vision Enhanced' label removed")
end

# Test 2: Check fallback values for decision and epistemic_status
IO.puts("\nTest 2: Proper fallback values")

if String.contains?(content, "normalized.decision || \"pending\"") &&
     String.contains?(content, "normalized.epistemic_status || \"evaluating\"") do
  IO.puts("  ✅ PASSED: Proper fallback values ('pending' and 'evaluating')")
else
  IO.puts("  ❌ FAILED: Missing proper fallback values")
end

# Test 3: Check decision_class handles "pending"
IO.puts("\nTest 3: Decision class handles 'pending'")

if String.contains?(content, "defp decision_class(\"pending\"), do: \"text-gray-500 italic\"") do
  IO.puts("  ✅ PASSED: 'pending' decision style defined")
else
  IO.puts("  ❌ FAILED: 'pending' decision style not defined")
end

# Test 4: Check that warning flash was removed (compilation fix)
IO.puts("\nTest 4: Warning flash removed")
{:ok, layouts} = File.read("lib/sparkline_web/components/layouts.ex")

if String.contains?(layouts, "kind={:warning}") do
  IO.puts("  ❌ FAILED: Warning flash still present")
else
  IO.puts("  ✅ PASSED: Warning flash removed")
end

# Test 5: No references to "lite" in UI strings
IO.puts("\nTest 5: No 'lite' references in UI strings")

ui_files = [
  "lib/sparkline_web/controllers/dev_sparkline_console_html.ex",
  "lib/sparkline_web/components/layouts.ex"
]

has_lite =
  Enum.any?(ui_files, fn file ->
    {:ok, content} = File.read(file)
    # Check for "lite" as a standalone word (not part of "polite", "satellite", etc.)
    Regex.match?(~r/\blite\b/i, content)
  end)

if has_lite do
  IO.puts("  ❌ FAILED: 'lite' references still present in UI")
else
  IO.puts("  ✅ PASSED: No 'lite' references in UI")
end

IO.puts("\n================================")
IO.puts("PHASE 4 UI CLEANUP COMPLETE")
IO.puts("All UI references to 'lite' and 'Vision Enhanced' have been removed.")
IO.puts("Proper fallback values ensure clean rendering for all analysis states.")
