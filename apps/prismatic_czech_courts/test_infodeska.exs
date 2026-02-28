#!/usr/bin/env elixir

# Test script for InfoDeska client
# Usage: mix run test_infodeska.exs

require Logger

Logger.configure(level: :info)

# Test court: OS Praha 1 (subjkod: 201001)
test_subjkod = "201001"

IO.puts("\n=== Czech Courts OSINT - InfoDeska Client Test ===\n")

IO.puts("Testing InfoDeska client on court: #{test_subjkod} (OS Praha 1)")
IO.puts("URL: https://infodeska.justice.cz/subjekt.aspx?subjkod=#{test_subjkod}\n")

# Test 1: Fetch court bulletin
IO.puts("Test 1: Fetching court bulletin...")

case PrismaticCzechCourts.fetch_court_bulletin(test_subjkod) do
  {:ok, bulletin} ->
    IO.puts("✅ SUCCESS: Bulletin fetched")
    IO.puts("  - Court: #{bulletin.metadata.court_name || "N/A"}")
    IO.puts("  - Subjkod: #{bulletin.subjkod}")
    IO.puts("  - Documents found: #{length(bulletin.documents)}")
    IO.puts("  - Fetched at: #{bulletin.metadata.fetched_at}")

    if !Enum.empty?(bulletin.documents) do
      IO.puts("\nFirst 3 documents:")
      bulletin.documents
      |> Enum.take(3)
      |> Enum.with_index(1)
      |> Enum.each(fn {doc, idx} ->
        IO.puts("  #{idx}. #{doc.title}")
        IO.puts("     Type: #{doc.document_type}")
        IO.puts("     Published: #{doc.published_at}")
        IO.puts("     ID: #{doc.document_id}")
      end)
    end

    {:ok, bulletin}

  {:error, reason} ->
    IO.puts("❌ FAILED: #{inspect(reason)}")
    {:error, reason}
end

IO.puts("\n")

# Test 2: List documents
IO.puts("Test 2: Listing documents...")

case PrismaticCzechCourts.list_documents(test_subjkod) do
  {:ok, documents} ->
    IO.puts("✅ SUCCESS: #{length(documents)} documents listed")
    {:ok, documents}

  {:error, reason} ->
    IO.puts("❌ FAILED: #{inspect(reason)}")
    {:error, reason}
end

IO.puts("\n")

# Test 3: Health check
IO.puts("Test 3: System health check...")

health = PrismaticCzechCourts.health_check()
IO.puts("Status: #{health.status}")
IO.puts("HTTP component: #{health.components.http}")
IO.puts("Timestamp: #{health.timestamp}")

IO.puts("\n=== Test Complete ===\n")
