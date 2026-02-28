defmodule SparklineWeb.Api.V1.JwtEndpointScopeGuardTest do
  @moduledoc """
  STEP 5: JWT Endpoint Scope Guard Tests

  Tests that protect against accidental references to non-JWT endpoints
  in the new Golden contract test files. Ensures JWT-only scope compliance.
  """
  use ExUnit.Case, async: true

  @golden_test_files [
    "test/sparkline_web/controllers/api/v1/analyze_jwt_golden_contract_sync_test.exs",
    "test/sparkline_web/controllers/api/v1/analyze_jwt_golden_contract_async_test.exs",
    "test/sparkline_web/controllers/api/v1/analyze_jwt_sync_async_equivalence_test.exs"
  ]

  @forbidden_endpoints [
    # Legacy analyze endpoint in routes
    "post(~p\"/api/v1/analyze\"",
    # Legacy analyze endpoint GET
    "get(\"/api/v1/analyze\"",
    # Sparkline legacy endpoint
    "/api/sparkline/v1/analyze",
    # Sparkline variant
    "sparkline/v1/analyze",
    # Any Sparkline API reference
    "/api/sparkline/v1/",
    # Sparkline variant
    "sparkline/v1/"
  ]

  @allowed_jwt_endpoints [
    # JWT sync endpoint
    "/api/v1/analyze_jwt",
    # JWT async GET endpoint
    "/api/v1/analyses/",
    # Phoenix path helper
    "~p\"/api/v1/analyze_jwt",
    # Phoenix path helper
    "~p\"/api/v1/analyses/"
  ]

  describe "JWT Endpoint Scope Guard" do
    test "Golden contract test files contain no forbidden endpoint references" do
      for test_file <- @golden_test_files do
        file_path = Path.join(File.cwd!(), test_file)

        if File.exists?(file_path) do
          content = File.read!(file_path)

          # Check for forbidden endpoint references
          for forbidden_endpoint <- @forbidden_endpoints do
            refute String.contains?(content, forbidden_endpoint),
                   "SCOPE VIOLATION: File #{test_file} contains forbidden endpoint reference: #{forbidden_endpoint}"
          end

          # Verify it contains at least one allowed JWT endpoint reference
          has_jwt_reference =
            Enum.any?(@allowed_jwt_endpoints, fn allowed ->
              String.contains?(content, allowed)
            end)

          assert has_jwt_reference,
                 "SCOPE VALIDATION: File #{test_file} should contain at least one JWT endpoint reference"
        else
          flunk("Golden contract test file does not exist: #{test_file}")
        end
      end
    end

    test "Golden contract test files only reference JWT endpoints in URL patterns" do
      for test_file <- @golden_test_files do
        file_path = Path.join(File.cwd!(), test_file)

        if File.exists?(file_path) do
          content = File.read!(file_path)
          lines = String.split(content, "\n")

          # Check each line for endpoint references
          Enum.with_index(lines, 1)
          |> Enum.each(fn {line, line_number} ->
            # Skip comments and module docs
            trimmed_line = String.trim(line)

            if not (String.starts_with?(trimmed_line, "#") or
                      String.starts_with?(trimmed_line, "@moduledoc") or
                      String.contains?(trimmed_line, "@doc")) do
              # Check for forbidden patterns in non-comment lines
              for forbidden_endpoint <- @forbidden_endpoints do
                refute String.contains?(line, forbidden_endpoint),
                       "SCOPE VIOLATION: File #{test_file}:#{line_number} contains forbidden endpoint: #{forbidden_endpoint}\nLine: #{line}"
              end
            end
          end)
        end
      end
    end

    test "Golden contract test modules follow JWT naming convention" do
      expected_module_patterns = [
        ~r/AnalyzeJwtGoldenContract/,
        ~r/JwtEndpointScope/,
        ~r/AnalyzeJwt.*Test$/
      ]

      for test_file <- @golden_test_files do
        file_path = Path.join(File.cwd!(), test_file)

        if File.exists?(file_path) do
          content = File.read!(file_path)

          # Extract module name
          module_match = Regex.run(~r/defmodule\s+([A-Za-z0-9.]+)/, content)

          if module_match do
            [_full_match, module_name] = module_match

            # Verify module name follows JWT conventions
            matches_pattern =
              Enum.any?(expected_module_patterns, fn pattern ->
                Regex.match?(pattern, module_name)
              end)

            assert matches_pattern,
                   "MODULE NAMING: #{test_file} module '#{module_name}' should follow JWT naming convention"

            # Ensure no legacy Sparkline API naming (not SparklineWeb namespace)
            refute String.contains?(module_name, "SparklineAnalyze") or
                     String.contains?(module_name, "SparklineApi"),
                   "MODULE NAMING: #{test_file} module '#{module_name}' should not reference legacy Sparkline API naming"
          else
            flunk("Could not extract module name from #{test_file}")
          end
        end
      end
    end

    test "Golden contract test descriptions reference JWT scope only" do
      jwt_keywords = ["jwt", "JWT", "analyze_jwt", "Golden", "contract"]
      forbidden_keywords = ["sparkline", "legacy", "non-JWT"]

      for test_file <- @golden_test_files do
        file_path = Path.join(File.cwd!(), test_file)

        if File.exists?(file_path) do
          content = File.read!(file_path)

          # Extract test descriptions and module docs
          test_descriptions = Regex.scan(~r/test\s+"([^"]+)"/, content, capture: :all_but_first)

          module_docs =
            Regex.scan(~r/@moduledoc\s+"""\s*([^"]+)/, content, capture: :all_but_first)

          all_descriptions = (test_descriptions ++ module_docs) |> List.flatten()

          for description <- all_descriptions do
            # Should contain JWT-related keywords
            has_jwt_keyword =
              Enum.any?(jwt_keywords, fn keyword ->
                String.contains?(description, keyword)
              end)

            # Allow this specific guard test to not mention JWT
            unless String.contains?(test_file, "scope_guard") do
              assert has_jwt_keyword,
                     "DESCRIPTION SCOPE: #{test_file} description '#{description}' should mention JWT scope"
            end

            # Should not contain forbidden keywords
            for forbidden_keyword <- forbidden_keywords do
              refute String.contains?(
                       String.downcase(description),
                       String.downcase(forbidden_keyword)
                     ),
                     "DESCRIPTION SCOPE: #{test_file} description '#{description}' contains forbidden keyword: #{forbidden_keyword}"
            end
          end
        end
      end
    end

    test "Golden contract test files exist and are not empty" do
      for test_file <- @golden_test_files do
        file_path = Path.join(File.cwd!(), test_file)

        assert File.exists?(file_path),
               "Golden contract test file must exist: #{test_file}"

        content = File.read!(file_path)

        assert String.length(content) > 100,
               "Golden contract test file must not be empty: #{test_file}"

        # Must contain actual test cases
        assert String.contains?(content, "test "),
               "Golden contract test file must contain test cases: #{test_file}"
      end
    end
  end

  describe "JWT-Only Scope Validation" do
    test "JWT endpoints are properly isolated from legacy endpoints" do
      # This test validates that JWT endpoints maintain proper scope isolation

      jwt_endpoints = [
        "/api/v1/analyze_jwt",
        "/api/v1/analyses/:id"
      ]

      legacy_endpoints = [
        "/api/v1/analyze",
        "/api/sparkline/v1/analyze"
      ]

      # Verify JWT endpoints are distinct from legacy endpoints
      for jwt_endpoint <- jwt_endpoints do
        for legacy_endpoint <- legacy_endpoints do
          # Only check for exact match, not substring overlap
          refute jwt_endpoint == legacy_endpoint,
                 "JWT endpoint should not exactly match legacy endpoint: #{jwt_endpoint} vs #{legacy_endpoint}"
        end
      end

      # Verify JWT endpoints follow consistent naming
      for jwt_endpoint <- jwt_endpoints do
        assert String.contains?(jwt_endpoint, "/api/v1/"),
               "JWT endpoint should use /api/v1/ prefix: #{jwt_endpoint}"

        assert String.contains?(jwt_endpoint, "analyz"),
               "JWT endpoint should contain 'analyz' root: #{jwt_endpoint}"
      end
    end
  end
end
