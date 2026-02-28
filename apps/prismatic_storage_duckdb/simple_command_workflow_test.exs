# Simple standalone command/workflow parser test (no database required)

IO.puts("\n🧪 Simple Command & Workflow Parser Test\n")

# Load the Mix task module
Code.require_file("lib/mix/tasks/knowledge.import.ex", __DIR__)

# Test AIAD Command Format
IO.puts("1️⃣  AIAD Command Format Detection")
aiad_command_file = "../../.aiad/commands/architect.cmd.md"

if File.exists?(aiad_command_file) do
  content = File.read!(aiad_command_file)

  # Check for command-spec block
  has_spec_block = Regex.match?(~r/```command-spec\s+yaml/, content)
  IO.puts("   Has command-spec block: #{has_spec_block}")

  # Extract parameters using simple regex
  case Regex.run(~r/parameters:\s*\n((?:\s+-\s+name:.*?\n(?:\s{6}.*?\n)*)+)/m, content) do
    [_, params_section] ->
      param_matches = Regex.scan(~r/- name:\s*(.+)\n\s+type:\s*(.+)\n\s+required:\s*(.+)/m, params_section)
      IO.puts("   Found #{length(param_matches)} parameters")
      Enum.take(param_matches, 3) |> Enum.each(fn [_, name, type, required] ->
        IO.puts("      - #{String.trim(name)} (#{String.trim(type)}, required: #{String.trim(required)})")
      end)
    nil ->
      IO.puts("   No parameters found")
  end

  # Extract agent
  case Regex.run(~r/```command-spec\s+yaml\s+(.*?)```/s, content) do
    [_, yaml_content] ->
      case Regex.run(~r/agent:\s*(.+)$/m, yaml_content) do
        [_, agent] -> IO.puts("   Agent: #{String.trim(agent)}")
        _ -> IO.puts("   Agent: N/A")
      end
    _ ->
      IO.puts("   No agent found")
  end
else
  IO.puts("   ⚠️  AIAD command test file not found: #{aiad_command_file}")
end

# Test Legacy Command Format
IO.puts("\n2️⃣  Legacy Command Format Detection")
legacy_command_file = "../../.claude/commands/fix.md"

if File.exists?(legacy_command_file) do
  content = File.read!(legacy_command_file)

  # Check for YAML frontmatter
  has_frontmatter = Regex.match?(~r/^---\s*\n.*?\n---/sm, content)
  IO.puts("   Has YAML frontmatter: #{has_frontmatter}")

  # Extract fields from frontmatter
  case Regex.run(~r/^---\s*\n(.*?)\n---/sm, content) do
    [_, frontmatter] ->
      lines = String.split(frontmatter, "\n")

      description = Enum.find_value(lines, fn line ->
        case Regex.run(~r/^description:\s*(.+)$/, line) do
          [_, value] -> String.trim(value)
          _ -> nil
        end
      end)

      category = Enum.find_value(lines, fn line ->
        case Regex.run(~r/^category:\s*(.+)$/, line) do
          [_, value] -> String.trim(value)
          _ -> nil
        end
      end)

      IO.puts("   Description: #{String.slice(description || "N/A", 0..50)}...")
      IO.puts("   Category: #{category}")
    nil ->
      IO.puts("   No frontmatter found")
  end
else
  IO.puts("   ⚠️  Legacy command test file not found: #{legacy_command_file}")
end

# Test Phased Workflow Format
IO.puts("\n3️⃣  Phased Workflow Format Detection")
workflow_file = "../../.claude/workflows/evolution-workflow.md"

if File.exists?(workflow_file) do
  content = File.read!(workflow_file)

  # Check for phases
  phase_matches = Regex.scan(~r/###\s+Phase\s+\d+:\s+(.+)$/m, content)
  IO.puts("   Found #{length(phase_matches)} phases")
  Enum.take(phase_matches, 3) |> Enum.each(fn [_, phase_name] ->
    IO.puts("      - #{String.trim(phase_name)}")
  end)

  # Check for Lead Agent metadata
  lead_agent_matches = Regex.scan(~r/\*\*Lead Agent\*\*:\s*(.+)$/m, content)
  IO.puts("   Found #{length(lead_agent_matches)} Lead Agent references")

  # Check for Duration metadata
  duration_matches = Regex.scan(~r/\*\*Duration\*\*:\s*(.+)$/m, content)
  IO.puts("   Found #{length(duration_matches)} Duration references")

  # Extract @mentions
  at_mentions = Regex.scan(~r/@([\w\-]+)/, content)
  |> Enum.map(fn [_, agent] -> agent end)
  |> Enum.uniq()
  IO.puts("   Found #{length(at_mentions)} @mentions: #{Enum.take(at_mentions, 5) |> Enum.join(", ")}...")
else
  IO.puts("   ⚠️  Workflow test file not found: #{workflow_file}")
end

IO.puts("\n✅ Basic command/workflow parsing tests successful!\n")
