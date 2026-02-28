# Test script for agent parser

IO.puts("\n🧪 Testing Agent Parser\n")
IO.puts(String.duplicate("═", 60))

# Test AIAD format
IO.puts("\n1️⃣  Testing AIAD Format Parser")
aiad_file = ".aiad/agents/llm-conversation-coordinator.agent.md"

if File.exists?(aiad_file) do
  content = File.read!(aiad_file)

  # Extract name
  name = Mix.Tasks.Knowledge.Import.extract_agent_name(aiad_file)
  IO.puts("   Name: #{name}")

  # Parse spec
  spec = Mix.Tasks.Knowledge.Import.parse_agent_spec(content)
  IO.puts("   Format: #{spec[:format]}")
  IO.puts("   ID: #{spec[:id]}")
  IO.puts("   Category: #{spec[:category]}")
  IO.puts("   Authority: #{spec[:authority]}")

  # Extract capabilities
  capabilities = Mix.Tasks.Knowledge.Import.extract_capabilities(content)
  IO.puts("   Capabilities (#{length(capabilities)}): #{Enum.take(capabilities, 3) |> Enum.join(", ")}...")

  # Extract domain
  domain = Mix.Tasks.Knowledge.Import.extract_domain(content)
  IO.puts("   Domain: #{domain}")

  # Extract hierarchy
  hierarchy = Mix.Tasks.Knowledge.Import.extract_hierarchy_level(content)
  IO.puts("   Hierarchy: #{hierarchy}")

  IO.puts("   ✅ AIAD parser working!")
else
  IO.puts("   ⚠️  AIAD test file not found")
end

# Test Legacy format
IO.puts("\n2️⃣  Testing Legacy Format Parser")
legacy_file = ".claude/agents/registry-syncer.md"

if File.exists?(legacy_file) do
  content = File.read!(legacy_file)

  # Extract name
  name = Mix.Tasks.Knowledge.Import.extract_agent_name(legacy_file)
  IO.puts("   Name: #{name}")

  # Parse spec
  spec = Mix.Tasks.Knowledge.Import.parse_agent_spec(content)
  IO.puts("   Format: #{spec[:format]}")
  IO.puts("   Name: #{spec[:name]}")
  IO.puts("   Classification: #{spec[:classification]}")
  IO.puts("   Authority: #{spec[:authority]}")

  # Extract capabilities
  capabilities = Mix.Tasks.Knowledge.Import.extract_capabilities(content)
  IO.puts("   Capabilities (#{length(capabilities)}): #{Enum.take(capabilities, 3) |> Enum.join(", ")}...")

  # Extract domain
  domain = Mix.Tasks.Knowledge.Import.extract_domain(content)
  IO.puts("   Domain: #{domain}")

  # Extract hierarchy
  hierarchy = Mix.Tasks.Knowledge.Import.extract_hierarchy_level(content)
  IO.puts("   Hierarchy: #{hierarchy}")

  IO.puts("   ✅ Legacy parser working!")
else
  IO.puts("   ⚠️  Legacy test file not found")
end

IO.puts("\n" <> String.duplicate("═", 60))
IO.puts("✅ Parser tests complete!\n")
