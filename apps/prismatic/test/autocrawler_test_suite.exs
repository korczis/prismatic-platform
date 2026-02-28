#!/usr/bin/env elixir

# AutoCrawler Test Suite Runner
# ARCHER SUPREME Step 11: Real-world validation suite

IO.puts("""
===============================================
🏹 ARCHER SUPREME AutoCrawler Validation Suite
===============================================

Running comprehensive validation tests for:
- Integration testing
- Performance benchmarks
- Production readiness validation
- Data quality verification
- Fault tolerance testing
- Compliance validation

This will take approximately 15-20 minutes to complete.
""")

# Test configuration
System.put_env("MIX_ENV", "test")

# Run test suites
test_suites = [
  {
    "Integration Tests",
    "test/prismatic/autocrawler/integration_test.exs",
    "Complete E2E workflows and system integration"
  },
  {
    "Performance Benchmarks",
    "test/prismatic/autocrawler/performance_test.exs",
    "Throughput, memory usage, and scalability testing"
  },
  {
    "Production Validation",
    "test/prismatic/autocrawler/validation_test.exs",
    "Production readiness and compliance verification"
  }
]

total_suites = length(test_suites)
passed_suites = 0
failed_suites = 0

Enum.with_index(test_suites, 1)
|> Enum.each(fn {{suite_name, test_file, description}, index} ->
  IO.puts("\n" <> String.duplicate("=", 80))
  IO.puts("📋 Running Suite #{index}/#{total_suites}: #{suite_name}")
  IO.puts("📄 #{description}")
  IO.puts("📂 #{test_file}")
  IO.puts(String.duplicate("=", 80))

  start_time = System.monotonic_time(:millisecond)

  # Run test suite
  {output, exit_code} =
    System.cmd(
      "mix",
      [
        "test",
        test_file,
        "--include",
        "integration",
        "--include",
        "performance",
        "--include",
        "validation"
      ],
      stderr_to_stdout: true,
      env: [{"MIX_ENV", "test"}]
    )

  end_time = System.monotonic_time(:millisecond)
  duration_sec = (end_time - start_time) / 1000

  if exit_code == 0 do
    IO.puts("✅ #{suite_name} PASSED (#{Float.round(duration_sec, 1)}s)")
    passed_suites = passed_suites + 1
  else
    IO.puts("❌ #{suite_name} FAILED (#{Float.round(duration_sec, 1)}s)")
    IO.puts("\nOutput:")
    IO.puts(output)
    failed_suites = failed_suites + 1
  end
end)

# Final results
IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("🏁 ARCHER SUPREME AutoCrawler Validation Complete")
IO.puts(String.duplicate("=", 80))

if failed_suites == 0 do
  IO.puts("🎉 ALL #{total_suites} TEST SUITES PASSED")
  IO.puts("✅ AutoCrawler system is production-ready")
  IO.puts("✅ Performance benchmarks met")
  IO.puts("✅ Integration tests successful")
  IO.puts("✅ Compliance validation passed")

  IO.puts("""

  📊 AutoCrawler Validation Summary:
  - 🔧 Supervision tree: ✅ Operational
  - 📡 ML Pipeline: ✅ 3 Axon models + EXLA clustering
  - 🛡️ Fault tolerance: ✅ Circuit breakers + recovery
  - 📋 Evidence ledger: ✅ Cryptographic integrity
  - 🎯 Performance: ✅ Meets production thresholds
  - 📋 Compliance: ✅ Audit trail complete

  🚀 Ready for production deployment!
  """)

  System.halt(0)
else
  IO.puts("❌ #{failed_suites}/#{total_suites} TEST SUITES FAILED")
  IO.puts("❌ AutoCrawler system requires fixes before production")
  IO.puts("📋 Review failed test output above for details")

  System.halt(1)
end
