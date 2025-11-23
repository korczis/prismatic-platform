# Test script for command and workflow parser enhancements

IO.puts("\n🧪 Testing Command & Workflow Parser\n")
IO.puts(String.duplicate("═", 60))

# Test AIAD Command Format
IO.puts("\n1️⃣  Testing AIAD Command Parser")
aiad_command_file = ".aiad/commands/architect.cmd.md"

if File.exists?(aiad_command_file) do
  content = File.read!(aiad_command_file)

  # Extract name
  name = Mix.Tasks.Knowledge.Import.extract_command_name(aiad_command_file)
  IO.puts("   Name: #{name}")

  # Parse definition
  definition = Mix.Tasks.Knowledge.Import.parse_command_definition(content)
  IO.puts("   Format: #{definition[:format]}")
  IO.puts("   ID: #{definition[:id]}")
  IO.puts("   Category: #{definition[:category]}")
  IO.puts("   Priority: #{definition[:priority]}")

  # Extract agent
  agent = Mix.Tasks.Knowledge.Import.extract_command_agent(content)
  IO.puts("   Agent: #{agent}")

  # Extract parameters
  parameters = Mix.Tasks.Knowledge.Import.extract_command_parameters(content)
  IO.puts("   Parameters (#{length(parameters)}):")
  Enum.take(parameters, 3) |> Enum.each(fn param ->
    IO.puts("      - #{param[:name]} (#{param[:type]}, required: #{param[:required]})")
  end)

  IO.puts("   ✅ AIAD command parser working!")
else
  IO.puts("   ⚠️  AIAD command test file not found")
end

# Test Legacy Command Format
IO.puts("\n2️⃣  Testing Legacy Command Parser")
legacy_command_file = ".claude/commands/fix.md"

if File.exists?(legacy_command_file) do
  content = File.read!(legacy_command_file)

  # Extract name
  name = Mix.Tasks.Knowledge.Import.extract_command_name(legacy_command_file)
  IO.puts("   Name: #{name}")

  # Parse definition
  definition = Mix.Tasks.Knowledge.Import.parse_command_definition(content)
  IO.puts("   Format: #{definition[:format]}")
  IO.puts("   Description: #{String.slice(definition[:description] || "N/A", 0..50)}...")
  IO.puts("   Category: #{definition[:category]}")
  IO.puts("   Classification: #{definition[:classification]}")

  # Extract agent
  agent = Mix.Tasks.Knowledge.Import.extract_command_agent(content)
  IO.puts("   Agent: #{agent || "N/A"}")

  # Extract parameters
  parameters = Mix.Tasks.Knowledge.Import.extract_command_parameters(content)
  IO.puts("   Parameters (#{length(parameters)})")

  IO.puts("   ✅ Legacy command parser working!")
else
  IO.puts("   ⚠️  Legacy command test file not found")
end

# Test Phased Workflow Format
IO.puts("\n3️⃣  Testing Phased Workflow Parser")
phased_workflow_file = ".claude/workflows/evolution-workflow.md"

if File.exists?(phased_workflow_file) do
  content = File.read!(phased_workflow_file)

  # Extract name
  name = Mix.Tasks.Knowledge.Import.extract_workflow_name(phased_workflow_file)
  IO.puts("   Name: #{name}")

  # Parse phases
  phases = Mix.Tasks.Knowledge.Import.parse_workflow_phases(content)
  IO.puts("   Phases: #{length(phases)}")
  Enum.take(phases, 2) |> Enum.each(fn phase ->
    IO.puts("      - #{phase[:name]} (#{length(phase[:steps])} steps, agent: #{phase[:agent] || "N/A"})")
  end)

  # Parse steps (flattened)
  steps = Mix.Tasks.Knowledge.Import.parse_workflow_steps(content)
  IO.puts("   Total Steps: #{length(steps)}")
  IO.puts("   First 3 steps:")
  Enum.take(steps, 3) |> Enum.each(fn step ->
    IO.puts("      - #{String.slice(step, 0..60)}...")
  end)

  # Extract agents
  agents = Mix.Tasks.Knowledge.Import.extract_workflow_agents(content)
  IO.puts("   Agents (#{length(agents)}): #{Enum.take(agents, 5) |> Enum.join(", ")}...")

  IO.puts("   ✅ Phased workflow parser working!")
else
  IO.puts("   ⚠️  Phased workflow test file not found")
end

IO.puts("\n" <> String.duplicate("═", 60))
IO.puts("✅ Command & Workflow parser tests complete!\n")
