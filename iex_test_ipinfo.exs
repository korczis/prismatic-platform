# Test IPInfo client in IEx
# Run with: c("iex_test_ipinfo.exs")

alias Prismatic.VisitorIntelligence.Enrichment.IpinfoClient

IO.puts "\n=== Testing IPInfo Enrichment ===\n"

# Test with Google DNS
IO.puts "Testing 8.8.8.8 (Google DNS)..."
case IpinfoClient.enrich_ip("8.8.8.8") do
  {:ok, data} ->
    IO.puts "✅ Success!"
    IO.inspect(data, pretty: true, limit: :infinity)
  {:error, reason} ->
    IO.puts "❌ Error: #{inspect(reason)}"
end

IO.puts "\n=== Rate Limit Status ===\n"
status = IpinfoClient.get_rate_limit_status()
IO.inspect(status, pretty: true)

:ok