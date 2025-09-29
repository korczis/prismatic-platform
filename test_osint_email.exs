#!/usr/bin/env elixir

# Test script to debug OSINT email functionality
Mix.install([])

IO.puts("=== OSINT Email Functionality Test ===")

# Test 1: Check if we can access the OSINT context
try do
  Code.require_file("apps/prismatic_web/lib/prismatic_web/contexts/osint.ex")
  IO.puts("✅ OSINT context loaded successfully")
rescue
  e ->
    IO.puts("❌ Failed to load OSINT context: #{inspect(e)}")
end

# Test 2: Check if PrismaticStorage is available
try do
  Code.require_file("apps/prismatic/lib/prismatic_storage.ex")
  IO.puts("✅ PrismaticStorage loaded successfully")
rescue
  e ->
    IO.puts("❌ Failed to load PrismaticStorage: #{inspect(e)}")
end

# Test 3: Try to create a simple OSINT report
test_email = "korczis@gmail.com"
IO.puts("\n=== Testing Email Investigation for: #{test_email} ===")

try do
  # Test report creation
  attrs = %{
    target: test_email,
    report_type: "email",
    operation_profile: "comprehensive",
    selected_modules: ["social_media", "reputation"],
    description: "Test email OSINT investigation for #{test_email}"
  }

  IO.puts("Test attributes: #{inspect(attrs)}")
  IO.puts("✅ Test setup complete")
rescue
  e ->
    IO.puts("❌ Test setup failed: #{inspect(e)}")
end

IO.puts("\n=== Test Complete ===")