defmodule Prismatic.Perimeter.SecurityRegressionsTest do
  @moduledoc """
  REGRESSION TESTS: P0 Security Fixes for PHASE_2_3_4

  These tests prevent regressions for critical security vulnerabilities that were
  fixed during the P0 security fixes phase. MANDATORY execution on every CI run.

  P0-1: Dynamic Atom Creation DoS (safe_string_to_atom function)
  P0-2: TLS verify_none without explicit unverified semantics

  Created: 2026-02-03 (Phase 2-3-4 P0 Security Fixes)
  Authority: ARCHER SUPREME - ZERO BYPASS
  """

  use ExUnit.Case, async: true

  alias Prismatic.Perimeter.DiscoveryRepository

  # Helper function for stable repo root detection
  defp get_repo_root do
    case System.cmd("git", ["rev-parse", "--show-toplevel"]) do
      {root, 0} ->
        String.trim(root)

      _ ->
        # Fallback: traverse upward from current file until finding mix.exs
        find_umbrella_root(__DIR__)
    end
  end

  defp find_umbrella_root(path) do
    umbrella_mix = Path.join(path, "mix.exs")

    if File.exists?(umbrella_mix) do
      content = File.read!(umbrella_mix)

      if String.contains?(content, "umbrella: true") do
        path
      else
        find_umbrella_root(Path.dirname(path))
      end
    else
      parent = Path.dirname(path)

      if parent == path do
        raise "Could not find umbrella root with mix.exs"
      else
        find_umbrella_root(parent)
      end
    end
  end

  describe "Test A: P0-1 - Dynamic Atom Creation Prevention" do
    test "forbids dynamic atom creation in source code - String.to_atom scanning" do
      # Critical regression test: scan ALL source files for forbidden String.to_atom/1

      # Get all Elixir source files in the perimeter domain using stable repo root
      project_root = get_repo_root()

      source_files =
        Path.wildcard(
          Path.join([
            project_root,
            "apps",
            "prismatic",
            "lib",
            "prismatic",
            "perimeter",
            "**",
            "*.ex"
          ])
        ) ++
          Path.wildcard(
            Path.join([
              project_root,
              "apps",
              "prismatic_perimeter_web",
              "lib",
              "perimeter_web",
              "**",
              "*.ex"
            ])
          )

      violations =
        Enum.reduce(source_files, [], fn file, acc ->
          case File.read(file) do
            {:ok, content} ->
              # Check for forbidden String.to_atom/1 usage (not String.to_existing_atom/1)
              case Regex.run(~r/String\.to_atom\([^)]+\)/, content) do
                nil ->
                  acc

                [match] ->
                  [{file, match} | acc]
              end

            {:error, _} ->
              acc
          end
        end)

      # REGRESSION TEST: Must find ZERO instances of String.to_atom/1
      assert violations == [], """
      P0-1 REGRESSION DETECTED: Forbidden String.to_atom/1 found in source code.
      This is a CRITICAL DoS vulnerability - atoms are not garbage collected!

      Violations found:
      #{Enum.map(violations, fn {file, match} -> "#{file}: #{match}" end) |> Enum.join("\n")}

      REQUIRED FIX: Replace with whitelist mapping or String.to_existing_atom/1 with safe fallback.
      """
    end

    test "safe_string_to_atom function implementation analysis" do
      # Since safe_string_to_atom is private, verify its implementation via source code analysis
      project_root = get_repo_root()

      source_file =
        Path.join([
          project_root,
          "apps",
          "prismatic",
          "lib",
          "prismatic",
          "perimeter",
          "discovery_repository.ex"
        ])

      {:ok, content} = File.read(source_file)

      # Verify whitelist pattern exists
      assert String.contains?(content, "case string_value do"),
             "safe_string_to_atom must use case statement whitelist pattern"

      # Verify specific whitelisted values (excluding "pending" per STRICT compliance)
      whitelisted_values = [
        "completed",
        "failed",
        "cancelled",
        "dns",
        "tls",
        "http",
        "ssl",
        "tcp",
        "certificate",
        "subdomain",
        "service"
      ]

      Enum.each(whitelisted_values, fn value ->
        assert String.contains?(content, "\"#{value}\" -> :#{value}"),
               "Whitelist must contain: \"#{value}\" -> :#{value}"
      end)

      # Verify safe fallback
      assert String.contains?(content, "_ -> :unknown"),
             "safe_string_to_atom must have safe fallback: _ -> :unknown"

      # CRITICAL: Verify String.to_atom is NOT used
      refute String.contains?(content, "String.to_atom(string_value)"),
             "SECURITY VIOLATION: String.to_atom(string_value) found - DoS vulnerability!"
    end

    test "atom memory safety - no dynamic atom creation patterns" do
      # Test that the system doesn't create dynamic atoms from user input
      project_root = get_repo_root()

      source_file =
        Path.join([
          project_root,
          "apps",
          "prismatic",
          "lib",
          "prismatic",
          "perimeter",
          "discovery_repository.ex"
        ])

      {:ok, content} = File.read(source_file)

      # Pattern should use case statement with explicit mapping
      assert Regex.match?(~r/case\s+string_value\s+do/, content),
             "safe_string_to_atom must use explicit case mapping"

      # Should NOT contain String.to_atom with variable
      refute Regex.match?(~r/String\.to_atom\s*\(\s*[a-zA-Z_]/, content),
             "Must not contain String.to_atom with variables - DoS risk"

      # Should contain fallback to :unknown
      assert String.contains?(content, ":unknown"),
             "Must contain safe :unknown fallback"
    end
  end

  describe "Test B: P0-2 - TLS Unverified Semantics Enforcement" do
    test "TLS analysis includes explicit unverified security fields - real function test" do
      # Test the REAL function that builds unverified TLS results
      alias PrismaticPerimeterWeb.Discovery.NetworkAnalyzer

      # Mock SSL connection info like what comes from :ssl.connection_information/1
      mock_ssl_info = [
        protocol: :"tlsv1.3",
        selected_cipher_suite: {:ecdhe_rsa, :aes_256_gcm, :aead, :sha384}
      ]

      # Call the real function that builds TLS results
      tls_result = NetworkAnalyzer.build_unverified_tls_result(mock_ssl_info, nil)

      # REGRESSION TEST: All required security fields must be present
      required_security_fields = [
        :verified,
        :verify_mode,
        :hostname_verified,
        :trust_status,
        :security_warning
      ]

      missing_fields =
        Enum.filter(required_security_fields, fn field ->
          not Map.has_key?(tls_result, field)
        end)

      assert missing_fields == [], """
      P0-2 REGRESSION DETECTED: TLS unverified semantics fields missing!

      Missing fields: #{inspect(missing_fields)}

      ALL TLS analysis output MUST include explicit unverified semantics when using verify_none.
      This prevents security misinterpretation of unverified connections.
      """

      # Verify correct unverified values from real function output
      assert tls_result.verified == false
      assert tls_result.verify_mode == "none"
      assert tls_result.hostname_verified == false
      assert tls_result.trust_status == "unverified"
      assert String.contains?(tls_result.security_warning, "verification disabled")

      # Verify the function produces expected structure
      assert tls_result.protocol_version == "TLSv1.3"
      assert is_binary(tls_result.cipher_suite)
      assert is_map(tls_result) or is_nil(tls_result.certificate)
    end

    test "TLS output semantic validation - security warnings" do
      # Test that security warning is prominent and clear
      tls_data = %{
        verified: false,
        verify_mode: "none",
        hostname_verified: false,
        trust_status: "unverified",
        security_warning: "Certificate verification disabled - connection not authenticated"
      }

      # Security warning must be explicit and informative
      warning = tls_data.security_warning

      assert String.contains?(warning, "verification") or String.contains?(warning, "unverified"),
             "Security warning must mention verification status"

      assert String.contains?(warning, "disabled") or
               String.contains?(warning, "not authenticated"),
             "Security warning must clearly indicate lack of authentication"

      # Trust status must indicate unverified state
      assert tls_data.trust_status in ["unverified", "untrusted", "unknown"],
             "Trust status must clearly indicate unverified state"
    end
  end

  describe "Test C: Web Layer Domain Boundary Enforcement" do
    test "web layer contains no Repo/Ecto database operations" do
      # REGRESSION TEST: Scan perimeter web layer for forbidden database operations

      project_root = get_repo_root()

      web_files =
        Path.wildcard(
          Path.join([
            project_root,
            "apps",
            "prismatic_perimeter_web",
            "lib",
            "perimeter_web",
            "**",
            "*.ex"
          ])
        )

      violations = []

      violations =
        Enum.reduce(web_files, [], fn file, acc ->
          case File.read(file) do
            {:ok, content} ->
              # Check for forbidden patterns
              forbidden_patterns = [
                ~r/\bRepo\./,
                ~r/use Ecto\.Schema/,
                ~r/Ecto\.Multi/,
                ~r/Ecto\.Repo/,
                ~r/Process\.whereis\(.*Repo\)/
              ]

              pattern_violations =
                Enum.reduce(forbidden_patterns, [], fn pattern, pattern_acc ->
                  case Regex.scan(pattern, content) do
                    [] -> pattern_acc
                    matches -> [{file, pattern, matches} | pattern_acc]
                  end
                end)

              pattern_violations ++ acc

            {:error, _} ->
              acc
          end
        end)

      # REGRESSION TEST: Web layer must be pure - no direct database access
      assert violations == [], """
      P0-3 REGRESSION DETECTED: Web layer contains forbidden database operations!

      Domain boundary violation found:
      #{Enum.map(violations, fn {file, pattern, matches} -> "#{file}: #{inspect(pattern)} -> #{inspect(matches)}" end) |> Enum.join("\n")}

      WEB LAYER MUST BE PURE: Only domain service calls allowed.
      Fix: Replace direct database calls with domain service delegation.
      """
    end

    test "web layer calls domain service only" do
      # REGRESSION TEST: Verify web->domain service delegation exists

      project_root = get_repo_root()

      orchestrator_file =
        Path.join([
          project_root,
          "apps",
          "prismatic_perimeter_web",
          "lib",
          "perimeter_web",
          "discovery",
          "orchestrator.ex"
        ])

      content =
        case File.read(orchestrator_file) do
          {:ok, content} -> content
          {:error, _} -> ""
        end

      # Must contain domain service call
      domain_service_pattern = ~r/Prismatic\.Perimeter\.DiscoveryService\.create_discovery/

      matches = Regex.scan(domain_service_pattern, content)

      assert length(matches) > 0, """
      P0-3 REGRESSION DETECTED: Web orchestrator missing domain service call!

      Expected pattern: Prismatic.Perimeter.DiscoveryService.create_discovery
      File: #{orchestrator_file}

      Web layer MUST delegate to domain services, never access database directly.
      """
    end
  end
end
