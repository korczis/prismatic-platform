#!/usr/bin/env elixir

# Test script to validate landing page update
# This script checks if the landing page can be updated successfully

IO.puts("Testing Landing Page Update...")

# Check if the modern landing file exists
modern_file = "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/lib/prismatic_web/live/landing_live_modern.ex"
original_file = "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/lib/prismatic_web/live/landing_live.ex"

if File.exists?(modern_file) do
  IO.puts("✓ Modern landing file exists")
else
  IO.puts("✗ Modern landing file missing")
end

if File.exists?(original_file) do
  IO.puts("✓ Original landing file exists")
else
  IO.puts("✗ Original landing file missing")
end

# Read modern file content
modern_content = File.read!(modern_file)
original_content = File.read!(original_file)

IO.puts("\nFile sizes:")
IO.puts("Modern: #{byte_size(modern_content)} bytes")
IO.puts("Original: #{byte_size(original_content)} bytes")

# Check for key content in modern version
key_checks = [
  {"Hero section", modern_content =~ "Enterprise Intelligence Platform"},
  {"Platform stats", modern_content =~ "platform_stats"},
  {"Feature cards", modern_content =~ "Storage Ecosystem"},
  {"Technology stack", modern_content =~ "Enterprise-Grade Technology"},
  {"CTA section", modern_content =~ "Ready to Transform"},
  {"Flowbite classes", modern_content =~ "bg-indigo-" and modern_content =~ "rounded-xl"},
  {"Proper functions", modern_content =~ "get_platform_stats"}
]

IO.puts("\nContent validation:")
Enum.each(key_checks, fn {name, result} ->
  status = if result, do: "✓", else: "✗"
  IO.puts("#{status} #{name}")
end)

IO.puts("\nTest files created:")
test_files = [
  "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/test/prismatic_web/flowbite/landing_live_test.exs",
  "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/test/prismatic_web/flowbite/landing_integration_test.exs",
  "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/test/prismatic_web/flowbite/landing_performance_test.exs",
  "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/test/prismatic_web/flowbite/landing_accessibility_test.exs",
  "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/test/prismatic_web/flowbite/landing_test_suite.exs"
]

Enum.each(test_files, fn file ->
  if File.exists?(file) do
    size = File.stat!(file).size
    IO.puts("✓ #{Path.basename(file)} (#{size} bytes)")
  else
    IO.puts("✗ #{Path.basename(file)} missing")
  end
end)

IO.puts("\nLanding page update validation complete.")
IO.puts("\nTo complete the update, run:")
IO.puts("cp #{modern_file} #{original_file}")
