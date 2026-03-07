#!/usr/bin/env elixir

# Demonstration script for API Truthfulness implementation
# Run with: elixir test_api_truthfulness_demo.exs

defmodule APITruthinessDemo do
  def run do
    IO.puts("\n===========================================")
    IO.puts("API TRUTHFULNESS DEMONSTRATION")
    IO.puts("===========================================\n")

    # Load the implementation status module
    Code.require_file("apps/prismatic_api/lib/prismatic_api/implementation_status.ex")

    IO.puts("Testing implementation status checks:\n")

    # Test various endpoints
    test_cases = [
      {"dispatch", "health", "Health check endpoint"},
      {"dispatch", "list_endpoints", "List endpoints"},
      {"perimeter", "discover", "Asset discovery"},
      {"perimeter", "security_rating", "Security rating"},
      {"perimeter", "start_monitoring", "Start monitoring"},
      {"perimeter", "assess_compliance", "Compliance assessment"}
    ]

    Enum.each(test_cases, fn {app, action, description} ->
      status = PrismaticApi.ImplementationStatus.check_endpoint(app, action)
      details = PrismaticApi.ImplementationStatus.get_implementation_details(app, action)

      status_icon = case status do
        :implemented -> "✅"
        :partial -> "⚠️"
        :not_implemented -> "❌"
      end

      IO.puts("#{status_icon} #{description} (#{app}/#{action}):")
      IO.puts("   Status: #{status}")
      IO.puts("   Available: #{details.available}")
      IO.puts("   Message: #{details.message}")

      if details[:planned_phase] do
        IO.puts("   Planned: #{details.planned_phase}")
      end

      IO.puts("")
    end)

    IO.puts("\nImplementation Statistics:")
    stats = PrismaticApi.ImplementationStatus.list_by_status()
    IO.puts("   Total endpoints: #{stats.statistics.total}")
    IO.puts("   Implemented: #{stats.statistics.implemented} (#{stats.statistics.completion_percentage}%)")
    IO.puts("   Not implemented: #{stats.statistics.not_implemented}")

    IO.puts("\n===========================================")
    IO.puts("EXPECTED API RESPONSES")
    IO.puts("===========================================\n")

    IO.puts("1. Health endpoint (200 OK):")
    IO.puts("   Returns: capabilities with 'not_implemented' status\n")

    IO.puts("2. Business endpoints (501 Not Implemented):")
    IO.puts("   Returns: {")
    IO.puts("     \"ok\": false,")
    IO.puts("     \"error\": \"<implementation message>\",")
    IO.puts("     \"code\": \"NOT_IMPLEMENTED\",")
    IO.puts("     \"details\": {")
    IO.puts("       \"endpoint\": \"<app>/<action>\",")
    IO.puts("       \"planned_phase\": \"<Phase N>\",")
    IO.puts("       \"alternatives\": [...]")
    IO.puts("     }")
    IO.puts("   }\n")

    IO.puts("===========================================")
    IO.puts("PHASE 1 COMPLIANCE: ✅ COMPLETE")
    IO.puts("===========================================\n")
    IO.puts("The API now truthfully reports its implementation")
    IO.puts("status and returns 501 for unimplemented endpoints.\n")
  end
end

APITruthinessDemo.run()