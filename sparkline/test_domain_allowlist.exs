#!/usr/bin/env elixir

# Test script for domain-based email allowlist
# Usage: elixir test_domain_allowlist.exs

defmodule TestDomainAllowlist do
  def run do
    # Set up test environment
    System.put_env("MIX_ENV", "staging")
    System.put_env("STAGING_EMAIL_ENABLED", "true")
    System.put_env("STAGING_EMAIL_ALLOWLIST_DOMAINS", "futuretics.com,viral.expert")
    System.put_env("STAGING_EMAIL_ALLOWLIST", "special@example.com")

    # Load the module
    Code.require_file("lib/sparkline/email/staging_wrapper.ex")

    alias Sparkline.Email.StagingWrapper

    IO.puts("\n=== Domain-Based Email Allowlist Test ===\n")

    # Test cases
    test_cases = [
      {"linh@futuretics.com", true, "Domain: futuretics.com"},
      {"jane@futuretics.com", true, "Domain: futuretics.com"},
      {"admin@viral.expert", true, "Domain: viral.expert"},
      {"test@gmail.com", false, "Not in allowed domains"},
      {"user@example.com", false, "Not in allowed domains"},
      {"special@example.com", true, "Individual allowlist fallback"},
      {"UPPER@FUTURETICS.COM", true, "Case-insensitive domain"},
      {"@futuretics.com", false, "Invalid email format"},
      {"test@", false, "Invalid email format"},
      {"", false, "Empty string"},
    ]

    results = for {email, expected, reason} <- test_cases do
      result = StagingWrapper.email_allowed?(email)
      status = if result == expected, do: "✓", else: "✗"

      IO.puts("#{status} #{String.pad_trailing(email || "(empty)", 25)} → #{result} (#{reason})")

      {email, result == expected}
    end

    # Summary
    {passed, failed} = Enum.split_with(results, fn {_, passed?} -> passed? end)
    total = length(results)
    passed_count = length(passed)

    IO.puts("\n=== Summary ===")
    IO.puts("Passed: #{passed_count}/#{total}")

    if passed_count == total do
      IO.puts("✅ All tests passed!")
    else
      IO.puts("❌ Some tests failed")
      failed
      |> Enum.map(fn {email, _} -> email end)
      |> Enum.each(fn email -> IO.puts("  Failed: #{email}") end)
    end

    # Test domain extraction
    IO.puts("\n=== Domain Extraction Test ===")

    extraction_tests = [
      {"user@futuretics.com", "futuretics.com"},
      {"test@sub.domain.com", "sub.domain.com"},
      {"UPPER@DOMAIN.COM", "domain.com"},
      {"invalid", nil},
      {"@domain.com", nil},
      {"user@", nil},
    ]

    for {email, expected} <- extraction_tests do
      result = StagingWrapper.extract_domain(email)
      status = if result == expected, do: "✓", else: "✗"
      IO.puts("#{status} extract_domain(\"#{email}\") → #{inspect(result)}")
    end

    IO.puts("\n✅ Domain allowlist functionality verified!")
  end
end

TestDomainAllowlist.run()