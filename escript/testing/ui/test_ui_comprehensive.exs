#!/usr/bin/env elixir

# Comprehensive UI Route Testing Script
# This script systematically tests all routes defined in the router
# and provides a detailed report of working vs failing routes

defmodule UITestSuite do
  @base_url "http://localhost:4001"

  # Define all routes to test based on router.ex
  @routes [
    # Core routes
    {"/", "Landing Page"},
    {"/dashboard", "Dashboard"},
    {"/health", "Health Check"},

    # Blackboard System
    {"/blackboard", "Blackboard Dashboard"},
    {"/blackboard/frames", "Blackboard Frames"},
    {"/blackboard/docs", "Blackboard Documentation"},

    # LLM Hub
    {"/llm", "LLM Hub"},

    # IDE System
    {"/ide", "IDE Workspace"},

    # Adapters
    {"/adapters", "Adapters Overview"},
    {"/adapters/new", "Create New Adapter"},
    {"/adapters/status", "Adapter Status"},
    {"/adapters/health", "Adapter Health"},
    {"/adapters/ets", "ETS Adapter"},
    {"/adapters/postgresql", "PostgreSQL Adapter"},
    {"/adapters/meilisearch", "Meilisearch Adapter"},
    {"/adapters/kuzudb", "KuzuDB Adapter"},
    {"/adapters/redis", "Redis Adapter"},

    # System Monitoring
    {"/system/cpu", "System CPU Monitoring"},
    {"/system/memory", "System Memory Monitoring"},
    {"/system/storage", "System Storage Monitoring"},

    # Analytics
    {"/analytics/operations", "Operations Analytics"},
    {"/analytics/latency", "Latency Analytics"},
    {"/analytics/ml", "ML Analytics"},
    {"/analytics/datascience", "Data Science Analytics"},
    {"/analytics/predictive", "Predictive Analytics"},
    {"/analytics/bi", "Business Intelligence Analytics"},

    # OSINT
    {"/osint", "OSINT Hub"},
    {"/osint/reports", "OSINT Reports"},
    {"/osint/graph", "OSINT Graph"},
    {"/osint/analyze", "OSINT Analysis"},
    {"/osint/analyze/email", "Email Analysis"},
    {"/osint/analyze/domain", "Domain Analysis"},
    {"/osint/email", "Email Investigation"},
    {"/osint/darkweb", "Dark Web Intelligence"},
    {"/osint/czech-legal", "Czech Legal OSINT"},
    {"/osint/eu/providers", "EU OSINT Providers"},

    # Enterprise
    {"/enterprise", "Enterprise Dashboard"},
    {"/enterprise/consolidation", "Enterprise Consolidation"},
    {"/enterprise/financial", "Enterprise Financial"},
    {"/enterprise/revenue", "Enterprise Revenue"},
    {"/enterprise/revenue/streams/123", "Revenue Streams"},
    {"/enterprise/revenue/metrics/123", "Revenue Metrics"},
    {"/enterprise/revenue/cohorts/123", "Revenue Cohorts"},
    {"/enterprise/revenue/channels/123", "Revenue Channels"},
    {"/enterprise/risk", "Enterprise Risk"},
    {"/enterprise/market", "Enterprise Market"},
    {"/enterprise/dependencies", "Enterprise Dependencies"},

    # Legal
    {"/legal/performance", "Legal Performance"},
    {"/legal/cases", "Legal Cases"},
    {"/legal/compliance", "Legal Compliance"},
    {"/legal/documents", "Legal Documents"},

    # Agents
    {"/agents", "Agent Registry"},
    {"/agents/management", "Agent Management"},
    {"/agents/coordination", "Agent Coordination"},
    {"/agents/performance", "Agent Performance"},

    # Settings
    {"/settings/system", "System Settings"},
    {"/settings/users", "User Settings"},
    {"/settings/security", "Security Settings"}
  ]

  def run_tests do
    IO.puts("🔍 Comprehensive UI Route Testing")
    IO.puts("=" <> String.duplicate("=", 50))
    IO.puts("Testing #{length(@routes)} routes on #{@base_url}")
    IO.puts("")

    results =
      @routes
      |> Enum.map(&test_route/1)
      |> Enum.group_by(& elem(&1, 1))

    print_summary(results)
    print_detailed_results(results)

    results
  end

  defp test_route({path, description}) do
    url = @base_url <> path

    case System.cmd("curl", ["-s", "-o", "/dev/null", "-w", "%{http_code}", url], stderr_to_stdout: true) do
      {output, 0} ->
        status_code = String.trim(output)
        case status_code do
          "200" -> {path, :success, description, status_code}
          "302" -> {path, :redirect, description, status_code}
          "404" -> {path, :not_found, description, status_code}
          "500" -> {path, :error, description, status_code}
          _ -> {path, :unknown, description, status_code}
        end
      {error, _} ->
        {path, :curl_error, description, error}
    end
  end

  defp print_summary(results) do
    total = length(@routes)
    success_count = length(Map.get(results, :success, []))
    error_count = length(Map.get(results, :error, []))
    redirect_count = length(Map.get(results, :redirect, []))
    not_found_count = length(Map.get(results, :not_found, []))

    IO.puts("📊 Test Summary")
    IO.puts("-" <> String.duplicate("-", 30))
    IO.puts("✅ Working (200): #{success_count}/#{total} (#{Float.round(success_count/total*100, 1)}%)")
    IO.puts("🔄 Redirects (302): #{redirect_count}/#{total}")
    IO.puts("❌ Server Errors (500): #{error_count}/#{total}")
    IO.puts("🚫 Not Found (404): #{not_found_count}/#{total}")
    IO.puts("")
  end

  defp print_detailed_results(results) do
    IO.puts("📋 Detailed Results")
    IO.puts("-" <> String.duplicate("-", 50))

    print_category("✅ Working Routes (200)", Map.get(results, :success, []))
    print_category("🔄 Redirected Routes (302)", Map.get(results, :redirect, []))
    print_category("❌ Server Error Routes (500)", Map.get(results, :error, []))
    print_category("🚫 Not Found Routes (404)", Map.get(results, :not_found, []))
    print_category("❓ Unknown Status Routes", Map.get(results, :unknown, []))
  end

  defp print_category(title, routes) do
    if length(routes) > 0 do
      IO.puts("\\n#{title}:")
      routes
      |> Enum.each(fn {path, _status, description, code} ->
        IO.puts("  #{code} #{path} - #{description}")
      end)
    end
  end
end

# Run the tests
case System.argv() do
  ["--help"] ->
    IO.puts("Usage: elixir test_ui_comprehensive.exs")
    IO.puts("Requires Phoenix server running on localhost:4001")
  _ ->
    UITestSuite.run_tests()
end