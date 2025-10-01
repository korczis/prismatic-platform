#!/usr/bin/env elixir

# Standalone test for InfoDeska client (no application start needed)

Mix.install([
  {:req, "~> 0.4"},
  {:floki, "~> 0.35"},
  {:finch, "~> 0.18"}
])

defmodule StandaloneTest do
  require Logger

  def test_infodeska do
    IO.puts("\n=== Standalone InfoDeska Test ===\n")

    # Test URL for OS Praha 1
    subjkod = "201001"
    url = "https://infodeska.justice.cz/subjekt.aspx?subjkod=#{subjkod}"

    IO.puts("Testing: #{url}")
    IO.puts("")

    # Make simple HTTP request
    case Req.get(url) do
      {:ok, %{status: 200, body: body}} ->
        IO.puts("✅ HTTP Request successful (200 OK)")
        IO.puts("   Body length: #{byte_size(body)} bytes")

        # Try to parse with Floki
        case Floki.parse_document(body) do
          {:ok, document} ->
            IO.puts("✅ HTML parsed successfully")

            # Extract title
            title = case Floki.find(document, "title") do
              [{_, _, [title_text]} | _] -> title_text
              _ -> "N/A"
            end
            IO.puts("   Page title: #{title}")

            # Try to find document table
            table_rows = Floki.find(document, "table tr")
            IO.puts("   Table rows found: #{length(table_rows)}")

            # Try different selectors
            all_tables = Floki.find(document, "table")
            IO.puts("   Total tables found: #{length(all_tables)}")

            # Look for any divs or containers
            divs = Floki.find(document, "div")
            IO.puts("   Divs found: #{length(divs)}")

            # Save HTML for inspection
            File.write!("/tmp/infodeska_response.html", body)
            IO.puts("\n📄 HTML saved to: /tmp/infodeska_response.html")

            if length(table_rows) > 0 do
              IO.puts("✅ Document table detected")
            else
              IO.puts("⚠️  No document table found - check HTML structure")
            end

          {:error, reason} ->
            IO.puts("❌ HTML parsing failed: #{inspect(reason)}")
        end

      {:ok, %{status: status}} ->
        IO.puts("⚠️  HTTP request returned status: #{status}")

      {:error, reason} ->
        IO.puts("❌ HTTP request failed: #{inspect(reason)}")
    end

    IO.puts("\n=== Test Complete ===\n")
  end
end

# Start Finch
{:ok, _} = Finch.start_link(name: TestFinch)

# Run test
StandaloneTest.test_infodeska()
