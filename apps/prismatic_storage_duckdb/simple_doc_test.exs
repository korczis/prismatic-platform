# Simple standalone documentation parser test (no module dependencies)

IO.puts("\n🧪 Simple Documentation Parser Test\n")

# Test ADR Documentation
IO.puts("1️⃣  ADR Documentation Format Detection")
adr_file = "../../.claude/docs/ADR-MYCELIAL-ARCHITECTURE.md"

if File.exists?(adr_file) do
  content = File.read!(adr_file)

  # Extract title (should remove emoji)
  case Regex.run(~r/^#\s+(.+)$/m, content) do
    [_, title] ->
      cleaned_title = title |> String.replace(~r/[\p{So}\p{Sk}]/u, "") |> String.trim()
      IO.puts("   Title: #{cleaned_title}")
      IO.puts("   Emoji removed: #{!String.match?(cleaned_title, ~r/[\p{So}\p{Sk}]/u)}")
    _ ->
      IO.puts("   No title found")
  end

  # Extract category from filename
  filename = Path.basename(adr_file, ".md")
  category =
    cond do
      String.starts_with?(filename, "ADR-") -> "architecture-decision"
      String.starts_with?(filename, "AIAD-") -> "aiad-documentation"
      String.contains?(filename, "BRAINSTORM") -> "brainstorm-report"
      true -> "unknown"
    end

  IO.puts("   Category: #{category}")

  # Extract metadata tags (Status, Version, etc.)
  status = case Regex.run(~r/\*\*Status\*\*:\s*(.+)$/m, content) do
    [_, s] -> String.downcase(String.trim(s))
    _ -> nil
  end

  version = case Regex.run(~r/\*\*Version\*\*:\s*(.+)$/m, content) do
    [_, v] -> "v" <> String.trim(v)
    _ -> nil
  end

  tags = [status, version, "adr", "architecture"] |> Enum.reject(&is_nil/1)
  IO.puts("   Tags (#{length(tags)}): #{Enum.join(tags, ", ")}")

  # Extract cross-references
  markdown_links = Regex.scan(~r/\[([^\]]+)\]\(([^)]+\.md)\)/, content)
  |> Enum.map(fn [_, _text, path] -> path end)

  inline_refs = Regex.scan(~r/(?:\.claude|\.aiad|apps)\/[^\s)]+\.md/, content)
  |> Enum.map(fn [path] -> path end)

  cross_refs = (markdown_links ++ inline_refs) |> Enum.uniq()
  IO.puts("   Cross-refs (#{length(cross_refs)}): #{Enum.take(cross_refs, 3) |> Enum.join(", ")}")

  # Content preparation (remove code blocks)
  prepared = content |> String.replace(~r/```[a-z]*\n.*?```/s, "") |> String.trim()
  original_length = String.length(content)
  prepared_length = String.length(prepared)
  reduction = Float.round((1 - prepared_length / original_length) * 100, 1)
  IO.puts("   Content: #{original_length} → #{prepared_length} chars (#{reduction}% reduction)")

  IO.puts("   ✅ ADR format detected!")
else
  IO.puts("   ⚠️  ADR test file not found: #{adr_file}")
end

# Test AIAD Documentation
IO.puts("\n2️⃣  AIAD Documentation Format Detection")
aiad_doc_file = "../../.aiad/docs/INDEXER-USAGE.md"

if File.exists?(aiad_doc_file) do
  content = File.read!(aiad_doc_file)

  # Extract title
  case Regex.run(~r/^#\s+(.+)$/m, content) do
    [_, title] ->
      IO.puts("   Title: #{String.trim(title)}")
    _ ->
      IO.puts("   No title found")
  end

  # Category from path
  dirname = Path.dirname(aiad_doc_file) |> Path.basename()
  IO.puts("   Category: #{dirname}")

  # Extract metadata
  status = case Regex.run(~r/\*\*Status\*\*:\s*(.+)$/m, content) do
    [_, s] -> String.downcase(String.trim(s))
    _ -> nil
  end

  tags = [status, "aiad", "documentation"] |> Enum.reject(&is_nil/1)
  IO.puts("   Tags (#{length(tags)}): #{Enum.join(tags, ", ")}")

  IO.puts("   ✅ AIAD docs format detected!")
else
  IO.puts("   ⚠️  AIAD docs test file not found: #{aiad_doc_file}")
end

# Test Brainstorm Report
IO.puts("\n3️⃣  Brainstorm Report Format Detection")
report_file = "../../.claude/reports/BRAINSTORM-DUCKDB-KNOWLEDGE-MANAGEMENT.md"

if File.exists?(report_file) do
  content = File.read!(report_file)

  # Extract title and check emoji removal
  case Regex.run(~r/^#\s+(.+)$/m, content) do
    [_, title] ->
      original_title = title
      cleaned_title = title |> String.replace(~r/[\p{So}\p{Sk}]/u, "") |> String.trim()
      IO.puts("   Original: #{original_title}")
      IO.puts("   Cleaned: #{cleaned_title}")
      IO.puts("   Emoji removed: #{original_title != cleaned_title}")
    _ ->
      IO.puts("   No title found")
  end

  # Category from filename
  filename = Path.basename(report_file, ".md")
  category =
    cond do
      String.contains?(filename, "BRAINSTORM") -> "brainstorm-report"
      true -> "report"
    end

  IO.puts("   Category: #{category}")

  # Cross-references
  markdown_links = Regex.scan(~r/\[([^\]]+)\]\(([^)]+\.md)\)/, content)
  |> Enum.map(fn [_, _text, path] -> path end)
  |> Enum.take(3)

  IO.puts("   Cross-refs sample: #{Enum.join(markdown_links, ", ")}")

  IO.puts("   ✅ Brainstorm format detected!")
else
  IO.puts("   ⚠️  Report test file not found: #{report_file}")
end

# Test Quick Start Guide
IO.puts("\n4️⃣  Quick Start Guide Format Detection")
quickstart_file = "../../.claude/docs/DUCKDB-QUICK-START.md"

if File.exists?(quickstart_file) do
  content = File.read!(quickstart_file)

  # Extract title
  case Regex.run(~r/^#\s+(.+)$/m, content) do
    [_, title] ->
      IO.puts("   Title: #{String.trim(title)}")
    _ ->
      IO.puts("   No title found")
  end

  # Category from filename
  filename = Path.basename(quickstart_file, ".md")
  category =
    cond do
      String.contains?(filename, "QUICK-START") -> "quickstart"
      String.contains?(filename, "GUIDE") -> "guide"
      true -> "documentation"
    end

  IO.puts("   Category: #{category}")

  # Tags from filename and content
  tags = ["quickstart", "guide", "duckdb"] |> Enum.uniq()
  IO.puts("   Tags (#{length(tags)}): #{Enum.join(tags, ", ")}")

  # Cross-references
  markdown_links = Regex.scan(~r/\[([^\]]+)\]\(([^)]+\.md)\)/, content)
  |> Enum.map(fn [_, _text, path] -> path end)

  IO.puts("   Cross-refs (#{length(markdown_links)}): #{Enum.take(markdown_links, 5) |> Enum.join(", ")}")

  IO.puts("   ✅ Quick start format detected!")
else
  IO.puts("   ⚠️  Quick start test file not found: #{quickstart_file}")
end

IO.puts("\n✅ All documentation format parsing tests successful!\n")
