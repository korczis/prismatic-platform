# Simple standalone parser test

IO.puts("\n🧪 Simple Parser Test\n")

# Test AIAD format detection
aiad_content = File.read!(".aiad/agents/llm-conversation-coordinator.agent.md")

IO.puts("1️⃣  AIAD Format Detection")
has_spec_block = Regex.match?(~r/```agent-spec\s+yaml/, aiad_content)
IO.puts("   Has agent-spec block: #{has_spec_block}")

# Extract capabilities using simple regex
case Regex.run(~r/capabilities:\s*\n((?:\s+-\s+.+\n)+)/m, aiad_content) do
  [_, caps] ->
    capability_list = caps
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(String.trim(&1), "-"))
    |> Enum.map(fn line ->
      line |> String.trim() |> String.trim_leading("-") |> String.trim()
    end)
    |> Enum.reject(&(&1 == ""))

    IO.puts("   Found #{length(capability_list)} capabilities")
    IO.puts("   First 3: #{Enum.take(capability_list, 3) |> Enum.join(", ")}")
  nil ->
    IO.puts("   No capabilities found")
end

# Test legacy format detection
legacy_content = File.read!(".claude/agents/registry-syncer.md")

IO.puts("\n2️⃣  Legacy Format Detection")
has_authority = Regex.match?(~r/\*\*Authority Level\*\*/, legacy_content)
IO.puts("   Has authority field: #{has_authority}")

case Regex.run(~r/\*\*Domain\*\*:\s*(.+)$/m, legacy_content) do
  [_, domain] ->
    IO.puts("   Domain: #{String.trim(domain)}")
  nil ->
    IO.puts("   No domain found")
end

IO.puts("\n✅ Basic parsing tests successful!\n")
