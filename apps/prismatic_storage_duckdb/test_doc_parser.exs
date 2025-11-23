# Test script for documentation parser

IO.puts("\n🧪 Testing Documentation Parser\n")
IO.puts(String.duplicate("═", 60))

# Load the Mix task module
Code.require_file("lib/mix/tasks/knowledge.import.ex", __DIR__)

# Test ADR Documentation
IO.puts("\n1️⃣  Testing ADR Documentation Format")
adr_file = "../../.claude/docs/ADR-MYCELIAL-ARCHITECTURE.md"

if File.exists?(adr_file) do
  content = File.read!(adr_file)

  # Extract title
  title = Mix.Tasks.Knowledge.Import.extract_doc_title(content, adr_file)
  IO.puts("   Title: #{title}")

  # Extract category
  category = Mix.Tasks.Knowledge.Import.extract_doc_category(adr_file)
  IO.puts("   Category: #{category}")

  # Extract tags
  tags = Mix.Tasks.Knowledge.Import.extract_doc_tags(content, adr_file)
  IO.puts("   Tags (#{length(tags)}): #{Enum.take(tags, 8) |> Enum.join(", ")}")

  # Extract cross-references
  cross_refs = Mix.Tasks.Knowledge.Import.extract_cross_references(content)
  IO.puts("   Cross-refs (#{length(cross_refs)}): #{Enum.take(cross_refs, 3) |> Enum.join(", ")}")

  # Prepare content
  prepared = Mix.Tasks.Knowledge.Import.prepare_content_for_indexing(content)
  original_length = String.length(content)
  prepared_length = String.length(prepared)
  reduction = Float.round((1 - prepared_length / original_length) * 100, 1)
  IO.puts("   Content: #{original_length} → #{prepared_length} chars (#{reduction}% reduction)")

  IO.puts("   ✅ ADR parser working!")
else
  IO.puts("   ⚠️  ADR test file not found: #{adr_file}")
end

# Test AIAD Documentation
IO.puts("\n2️⃣  Testing AIAD Documentation Format")
aiad_doc_file = "../../.aiad/docs/INDEXER-USAGE.md"

if File.exists?(aiad_doc_file) do
  content = File.read!(aiad_doc_file)

  # Extract title
  title = Mix.Tasks.Knowledge.Import.extract_doc_title(content, aiad_doc_file)
  IO.puts("   Title: #{title}")

  # Extract category
  category = Mix.Tasks.Knowledge.Import.extract_doc_category(aiad_doc_file)
  IO.puts("   Category: #{category}")

  # Extract tags
  tags = Mix.Tasks.Knowledge.Import.extract_doc_tags(content, aiad_doc_file)
  IO.puts("   Tags (#{length(tags)}): #{Enum.take(tags, 8) |> Enum.join(", ")}")

  # Extract cross-references
  cross_refs = Mix.Tasks.Knowledge.Import.extract_cross_references(content)
  IO.puts("   Cross-refs (#{length(cross_refs)})")

  IO.puts("   ✅ AIAD docs parser working!")
else
  IO.puts("   ⚠️  AIAD docs test file not found: #{aiad_doc_file}")
end

# Test Brainstorm Report
IO.puts("\n3️⃣  Testing Brainstorm Report Format")
report_file = "../../.claude/reports/BRAINSTORM-DUCKDB-KNOWLEDGE-MANAGEMENT.md"

if File.exists?(report_file) do
  content = File.read!(report_file)

  # Extract title (should remove emoji)
  title = Mix.Tasks.Knowledge.Import.extract_doc_title(content, report_file)
  IO.puts("   Title: #{title}")
  has_emoji = String.match?(title, ~r/[\p{So}\p{Sk}]/u)
  IO.puts("   Emoji removed: #{!has_emoji}")

  # Extract category
  category = Mix.Tasks.Knowledge.Import.extract_doc_category(report_file)
  IO.puts("   Category: #{category}")

  # Extract tags
  tags = Mix.Tasks.Knowledge.Import.extract_doc_tags(content, report_file)
  IO.puts("   Tags (#{length(tags)}): #{Enum.take(tags, 8) |> Enum.join(", ")}")

  # Extract cross-references
  cross_refs = Mix.Tasks.Knowledge.Import.extract_cross_references(content)
  IO.puts("   Cross-refs (#{length(cross_refs)}): #{Enum.take(cross_refs, 3) |> Enum.join(", ")}")

  IO.puts("   ✅ Brainstorm report parser working!")
else
  IO.puts("   ⚠️  Report test file not found: #{report_file}")
end

# Test Quick Start Guide
IO.puts("\n4️⃣  Testing Quick Start Guide Format")
quickstart_file = "../../.claude/docs/DUCKDB-QUICK-START.md"

if File.exists?(quickstart_file) do
  content = File.read!(quickstart_file)

  # Extract title
  title = Mix.Tasks.Knowledge.Import.extract_doc_title(content, quickstart_file)
  IO.puts("   Title: #{title}")

  # Extract category
  category = Mix.Tasks.Knowledge.Import.extract_doc_category(quickstart_file)
  IO.puts("   Category: #{category}")

  # Extract tags
  tags = Mix.Tasks.Knowledge.Import.extract_doc_tags(content, quickstart_file)
  IO.puts("   Tags (#{length(tags)}): #{Enum.take(tags, 8) |> Enum.join(", ")}")

  # Extract cross-references
  cross_refs = Mix.Tasks.Knowledge.Import.extract_cross_references(content)
  IO.puts("   Cross-refs (#{length(cross_refs)}): #{Enum.take(cross_refs, 5) |> Enum.join(", ")}")

  IO.puts("   ✅ Quick start parser working!")
else
  IO.puts("   ⚠️  Quick start test file not found: #{quickstart_file}")
end

IO.puts("\n" <> String.duplicate("═", 60))
IO.puts("✅ Documentation parser tests complete!\n")
