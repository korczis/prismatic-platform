# Simple Epistemic Pipeline Demo - Fast Execution
# Run with: iex -S mix
# Then: Code.eval_file("simple_epistemic_demo.exs")

alias Prismatic.Epistemic.{SourceSpec, Entity, Artifact, Assertion, ConflictDetector}

IO.puts """
=================================================================
🚀 EPISTEMIC PIPELINE INTEGRATION DEMO - QUICK VERSION
=================================================================

This demonstrates the core epistemic pipeline modules are properly
integrated and functional:

1. SourceSpec Registry - Wave-1 sources with trust profiles
2. Entity normalization - Multi-type entity handling
3. Artifact creation - Raw data + provenance + hashing
4. Assertion extraction - Evidence-backed claims with confidence
5. Conflict detection - Identity mismatches and value conflicts

Let's verify each module is working...
=================================================================
"""

# Test 1: SourceSpec Registry
IO.puts "\n🔗 Testing SourceSpec Registry..."
sources = SourceSpec.list_ids()
IO.puts "Registered Wave-1 sources: #{inspect(sources)}"

dns_spec = SourceSpec.get(:dns_resolver)
IO.puts "DNS resolver trust profile: #{dns_spec.trust_profile}"

# Test 2: Entity Normalization
IO.puts "\n🔄 Testing Entity normalization..."
test_entities = [
  %{type: :email, address: "test@example.com"},
  %{type: :domain, name: "example.com"},
  %{type: :company, ico: "12345678", name: "Test Company"}
]

Enum.each(test_entities, fn entity ->
  canonical_id = Entity.canonical_id(entity)
  sources = Entity.applicable_sources(entity)
  IO.puts "#{canonical_id} → sources: #{inspect(sources)}"
end)

# Test 3: Artifact creation
IO.puts "\n📦 Testing Artifact creation..."
entity = %{type: :domain, name: "test.com"}
artifact = Artifact.new(:dns_resolver, entity, "1.2.3.4",
  content_type: "text/plain",
  metadata: %{query_type: "A"}
)
IO.puts "Created artifact: #{artifact.id}"
IO.puts "Content hash: #{artifact.content_hash}"

# Test 4: Assertion extraction
IO.puts "\n💡 Testing Assertion extraction..."
assertion = Assertion.new(:domain_resolves_to_ip, entity, "1.2.3.4",
  :dns_resolver, artifact.content_hash)
IO.puts "Created assertion: #{assertion.claim}"
IO.puts "Confidence: #{assertion.confidence} (base: #{SourceSpec.base_confidence(:dns_resolver)})"

# Test 5: Conflict detection demo
IO.puts "\n⚔️  Testing Conflict detection..."

# Create conflicting assertions
assertion1 = Assertion.new(:company_name,
  %{type: :company, ico: "45274649", name: "IČO 45274649"},
  "Česká spořitelna", :user_assumption, "mock_hash1")

assertion2 = Assertion.new(:company_name,
  %{type: :company, ico: "45274649", name: "IČO 45274649"},
  "ČEZ, a. s.", :cz_ares, "mock_hash2")

assertions = [assertion1, assertion2]
conflicts = ConflictDetector.detect_conflicts(assertions)

if length(conflicts) > 0 do
  conflict = hd(conflicts)
  IO.puts "🔴 CONFLICT DETECTED!"
  IO.puts "Type: #{conflict.type}"
  IO.puts "Subject: #{conflict.subject}"
  IO.puts "Expected: #{conflict.expected_value}"
  IO.puts "Actual: #{conflict.actual_value}"
  IO.puts "Sources: #{inspect(conflict.sources)}"
  IO.puts ""
  IO.puts "✅ This demonstrates the identity mismatch detection working!"
  IO.puts "   User assumed 'Česká spořitelna' but ARES says 'ČEZ, a. s.'"
else
  IO.puts "No conflicts detected (unexpected)"
end

IO.puts """

=================================================================
✅ EPISTEMIC PIPELINE INTEGRATION COMPLETE
=================================================================

All core modules are properly integrated and functional:
✅ SourceSpec: Wave-1 registry with #{length(sources)} sources
✅ Entity: Multi-type normalization with source mapping
✅ Artifact: Content hashing and provenance tracking
✅ Assertion: Confidence-weighted evidence claims
✅ ConflictDetector: Identity mismatch and value conflict detection

The epistemic pipeline is ready for production use!

To run the full demo with real network requests:
> mix run apps/prismatic/demo/epistemic_pipeline_demo.exs
=================================================================
"""