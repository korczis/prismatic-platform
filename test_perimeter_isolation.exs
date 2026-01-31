#!/usr/bin/env elixir

# Test script to verify which applications are loaded under PRISMATIC_PRODUCT=perimeter

IO.puts("\n========================================")
IO.puts("PRISMATIC_PRODUCT=#{System.get_env("PRISMATIC_PRODUCT") || "not set"}")
IO.puts("========================================\n")

# Wait for applications to load
Process.sleep(2000)

# Get all loaded applications
loaded = Application.loaded_applications()

# Separate perimeter and non-perimeter apps
perimeter_apps = loaded |> Enum.filter(fn {app, _, _} ->
  app |> to_string() |> String.contains?("perimeter")
end)

prismatic_apps = loaded |> Enum.filter(fn {app, _, _} ->
  app_str = app |> to_string()
  String.starts_with?(app_str, "prismatic") and not String.contains?(app_str, "perimeter")
end)

ai_drift_apps = loaded |> Enum.filter(fn {app, _, _} ->
  app |> to_string() |> String.contains?("ai_drift")
end)

sparkline_apps = loaded |> Enum.filter(fn {app, _, _} ->
  app |> to_string() |> String.contains?("sparkline")
end)

# Display results
IO.puts("PERIMETER APPS (#{length(perimeter_apps)}):")
perimeter_apps |> Enum.each(fn {app, desc, _version} ->
  IO.puts("  ✓ #{app} - #{desc}")
end)

IO.puts("\nOTHER PRISMATIC APPS (#{length(prismatic_apps)}):")
prismatic_apps |> Enum.each(fn {app, desc, _version} ->
  IO.puts("  • #{app} - #{desc}")
end)

if length(ai_drift_apps) > 0 do
  IO.puts("\n⚠️  AI DRIFT APPS (should be disabled in perimeter mode):")
  ai_drift_apps |> Enum.each(fn {app, desc, _version} ->
    IO.puts("  ✗ #{app} - #{desc}")
  end)
end

if length(sparkline_apps) > 0 do
  IO.puts("\n⚠️  SPARKLINE APPS (should be disabled in perimeter mode):")
  sparkline_apps |> Enum.each(fn {app, desc, _version} ->
    IO.puts("  ✗ #{app} - #{desc}")
  end)
end

# Check which applications are actually started
IO.puts("\n========================================")
IO.puts("STARTED APPLICATIONS:")
IO.puts("========================================")

started = Application.started_applications()
started_perimeter = started |> Enum.filter(fn {app, _, _} ->
  app |> to_string() |> String.contains?("perimeter")
end)

started_other_prismatic = started |> Enum.filter(fn {app, _, _} ->
  app_str = app |> to_string()
  String.starts_with?(app_str, "prismatic") and not String.contains?(app_str, "perimeter")
end)

IO.puts("\nSTARTED PERIMETER APPS (#{length(started_perimeter)}):")
started_perimeter |> Enum.each(fn {app, desc, _version} ->
  IO.puts("  ✓ #{app} - #{desc}")
end)

IO.puts("\nSTARTED OTHER PRISMATIC APPS (#{length(started_other_prismatic)}):")
started_other_prismatic |> Enum.each(fn {app, desc, _version} ->
  IO.puts("  • #{app} - #{desc}")
end)

IO.puts("\n========================================")
IO.puts("EVIDENCE: Application isolation test complete")
IO.puts("========================================\n")
