#!/usr/bin/env elixir

# Test script to validate OpenAPI schema fixes
# Run with: elixir test_openapi_schemas.exs

Mix.install([
  {:open_api_spex, "~> 3.12"}
])

defmodule TestSchemas do
  require OpenApiSpex
  alias OpenApiSpex.Schema

  def test_vulnerability_schemas do
    IO.puts("\n=== Testing Vulnerability API Schemas ===")

    # Read the file content
    path = "apps/prismatic_perimeter_web/lib/perimeter_web/schemas/vulnerability_api.ex"
    content = File.read!(path)

    # Check for direct module references (the bad pattern)
    bad_patterns = [
      ~r/items:\s+[A-Z]\w+(?:\s|$)/,  # items: ModuleName
      ~r/meta:\s+[A-Z]\w+(?:\s|$)/,    # meta: ModuleName
      ~r/vulnerability:\s+[A-Z]\w+(?:\s|$)/,  # vulnerability: ModuleName
      ~r/risk_score:\s+[A-Z]\w+(?:\s|$)/,     # risk_score: ModuleName
      ~r/rating:\s+[A-Z]\w+(?:\s|$)/          # rating: ModuleName
    ]

    # Check for good patterns (the fix)
    good_patterns = [
      ~r/items:\s+%Schema\{"?\$ref"?:/,  # items: %Schema{"$ref":
      ~r/meta:\s+%Schema\{"?\$ref"?:/,   # meta: %Schema{"$ref":
      ~r/vulnerability:\s+%Schema\{"?\$ref"?:/,  # vulnerability: %Schema{"$ref":
      ~r/risk_score:\s+%Schema\{"?\$ref"?:/,     # risk_score: %Schema{"$ref":
      ~r/rating:\s+%Schema\{"?\$ref"?:/          # rating: %Schema{"$ref":
    ]

    found_bad = Enum.filter(bad_patterns, fn pattern ->
      Regex.match?(pattern, content)
    end)

    found_good = Enum.filter(good_patterns, fn pattern ->
      Regex.match?(pattern, content)
    end)

    if length(found_bad) > 0 do
      IO.puts("❌ Found #{length(found_bad)} BAD patterns (direct module references)")
      Enum.each(found_bad, fn pattern ->
        IO.puts("   - Pattern: #{inspect(pattern.source)}")
      end)
    else
      IO.puts("✅ No direct module references found")
    end

    if length(found_good) > 0 do
      IO.puts("✅ Found #{length(found_good)} GOOD patterns (proper $ref usage)")
    else
      IO.puts("⚠️  No proper $ref patterns found")
    end
  end

  def check_all_schema_files do
    schema_files = [
      "vulnerability_api.ex",
      "compliance_api.ex",
      "risk_scoring_api.ex",
      "security_rating_api.ex"
    ]

    Enum.each(schema_files, fn file ->
      IO.puts("\n📄 Checking #{file}...")
      path = "apps/prismatic_perimeter_web/lib/perimeter_web/schemas/#{file}"

      if File.exists?(path) do
        content = File.read!(path)

        # Look for the problematic patterns
        problems = []

        # Check for direct module references in items
        if Regex.match?(~r/items:\s+[A-Z]\w+(?:\s|,|\}|$)/, content) do
          problems = ["Direct module reference in items:" | problems]
        end

        # Check for direct module references in properties
        property_patterns = [
          {"vulnerability", ~r/vulnerability:\s+[A-Z]\w+(?:\s|,|\}|$)/},
          {"risk_score", ~r/risk_score:\s+[A-Z]\w+(?:\s|,|\}|$)/},
          {"rating", ~r/rating:\s+[A-Z]\w+(?:\s|,|\}|$)/},
          {"meta", ~r/meta:\s+[A-Z]\w+\.[\w.]+(?:\s|,|\}|$)/}  # Fully qualified module
        ]

        Enum.each(property_patterns, fn {name, pattern} ->
          if Regex.match?(pattern, content) do
            problems = ["Direct module reference in #{name}:" | problems]
          end
        end)

        if length(problems) > 0 do
          IO.puts("  ❌ Issues found:")
          Enum.each(problems, fn problem ->
            IO.puts("     - #{problem}")
          end)
        else
          IO.puts("  ✅ No direct module references found")
        end

        # Count proper references
        proper_refs = Regex.scan(~r/%Schema\{"?\$ref"?:/, content)
        IO.puts("  ℹ️  Found #{length(proper_refs)} proper $ref patterns")
      else
        IO.puts("  ⚠️  File not found: #{path}")
      end
    end)
  end
end

IO.puts("🔍 OpenAPI Schema Reference Validation")
IO.puts("=" |> String.duplicate(50))

TestSchemas.check_all_schema_files()

IO.puts("\n" <> String.duplicate("=", 50))
IO.puts("✨ Validation Complete")
IO.puts("\nExpected pattern: %Schema{\"$ref\": \"#/components/schemas/Name\"}")
IO.puts("Problematic pattern: items: ModuleName (serializes as string)")