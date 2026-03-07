#!/usr/bin/env elixir

# Test script for IPInfo enrichment

IO.puts "\n=== Testing IPInfo Enrichment Provider ===\n"

# Start required applications
Application.ensure_all_started(:httpoison)
Application.ensure_all_started(:prismatic)

# Start the IPInfo client GenServer
{:ok, _pid} = Prismatic.VisitorIntelligence.Enrichment.IpinfoClient.start_link([])

# Test IPs
test_ips = [
  {"8.8.8.8", "Google DNS"},
  {"1.1.1.1", "Cloudflare DNS"},
  {"192.168.1.1", "Private IP (should be marked as bogon)"},
  {"93.184.216.34", "Example.com"}
]

IO.puts "Testing IP enrichment with IPInfo API...\n"

Enum.each(test_ips, fn {ip, description} ->
  IO.puts "Testing #{ip} (#{description})..."

  case Prismatic.VisitorIntelligence.Enrichment.IpinfoClient.enrich_ip(ip) do
    {:ok, data} ->
      IO.puts "  ✅ Success!"
      IO.puts "  Country: #{data[:country] || "N/A"}"
      IO.puts "  City: #{data[:city] || "N/A"}"
      IO.puts "  Organization: #{data[:org] || "N/A"}"
      IO.puts "  Location: #{data[:location] || "N/A"}"
      IO.puts "  Timezone: #{data[:timezone] || "N/A"}"

      if data[:bogon] do
        IO.puts "  ⚠️  This is a bogon IP (private/reserved)"
      end

    {:error, reason} ->
      IO.puts "  ❌ Error: #{inspect(reason)}"
  end

  IO.puts ""
end)

# Check rate limit status
IO.puts "Checking rate limit status..."
status = Prismatic.VisitorIntelligence.Enrichment.IpinfoClient.get_rate_limit_status()
IO.puts "  Requests used today: #{status.requests_used}/#{status.limit}"
IO.puts "  Requests remaining: #{status.requests_remaining}"
IO.puts "  Resets at: #{status.resets_at}"
IO.puts "  Cache hits: #{status.stats.hits}"
IO.puts "  Cache misses: #{status.stats.misses}"
IO.puts "  API calls: #{status.stats.api_calls}"
IO.puts "  Errors: #{status.stats.errors}"

IO.puts "\n✅ IPInfo enrichment test complete!"