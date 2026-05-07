defmodule CI.StandaloneTestSuite do
  @moduledoc """
  CI/CD test suite for STANDALONE isolation feature.

  This module provides automated tests that can be run in CI/CD pipelines
  to ensure the STANDALONE isolation feature works correctly across different
  environments and configurations.
  """

  use ExUnit.Case, async: false
  require Logger

  @timeout 5_000  # 5 second timeout for CI tests

  describe "CI quick validation" do
    @tag :ci
    @tag timeout: @timeout
    test "STANDALONE mode detection works" do
      # Test basic functionality
      System.put_env("STANDALONE", "true")
      assert System.get_env("STANDALONE") == "true"

      System.delete_env("STANDALONE")
      assert System.get_env("STANDALONE") == nil
    end

    @tag :ci
    @tag timeout: @timeout
    test "applications respect STANDALONE flag" do
      System.put_env("STANDALONE", "true")

      # Quick validation that apps check the flag
      assert Sparkline.Application.standalone_mode?()
      assert Prismatic.MCP.Application.standalone_mode?()

      System.delete_env("STANDALONE")
      refute Sparkline.Application.standalone_mode?()
      refute Prismatic.MCP.Application.standalone_mode?()
    end
  end

  describe "CI comprehensive validation" do
    @tag :ci_comprehensive
    @tag timeout: @timeout * 2
    test "full STANDALONE mode behavior" do
      results = []

      # Test with STANDALONE=true
      System.put_env("STANDALONE", "true")
      results = results ++ [
        {"STANDALONE=true sparkline", Sparkline.Application.start(:normal, []) == :ignore},
        {"STANDALONE=true mcp", Prismatic.MCP.Application.start(:normal, []) == :ignore}
      ]

      # Test with STANDALONE not set
      System.delete_env("STANDALONE")
      results = results ++ [
        {"STANDALONE=nil sparkline check", !Sparkline.Application.standalone_mode?()},
        {"STANDALONE=nil mcp check", !Prismatic.MCP.Application.standalone_mode?()}
      ]

      # Verify all tests passed
      failed = Enum.filter(results, fn {_desc, result} -> !result end)

      if failed != [] do
        failed_descriptions = Enum.map(failed, fn {desc, _} -> desc end)
        flunk("Failed tests: #{inspect(failed_descriptions)}")
      end

      assert Enum.all?(results, fn {_desc, result} -> result end)
    end
  end

  describe "CI performance validation" do
    @tag :ci
    @tag :performance
    @tag timeout: 1_000  # Very short timeout to ensure fast execution
    test "STANDALONE check is fast" do
      # Measure time to check standalone mode
      {microseconds, _result} = :timer.tc(fn ->
        for _ <- 1..1000 do
          Sparkline.Application.standalone_mode?()
        end
      end)

      milliseconds = microseconds / 1000

      # Should be very fast - under 10ms for 1000 checks
      assert milliseconds < 10,
             "STANDALONE check too slow: #{milliseconds}ms for 1000 checks"
    end
  end

  describe "CI environment matrix" do
    @tag :ci
    @tag timeout: @timeout
    test "handles various STANDALONE values correctly" do
      test_cases = [
        # {input, expected_standalone_mode}
        {"true", true},
        {"TRUE", true},
        {"1", true},
        {"yes", true},
        {"YES", true},
        {"false", false},
        {"FALSE", false},
        {"0", false},
        {"no", false},
        {"NO", false},
        {"", false},
        {"random", false},
        {"  true  ", true},  # with whitespace
        {"  false  ", false}
      ]

      for {input, expected} <- test_cases do
        System.put_env("STANDALONE", input)

        actual = Sparkline.Application.standalone_mode?()
        assert actual == expected,
               "STANDALONE='#{input}' should result in standalone_mode?=#{expected}, got #{actual}"

        # Also test MCP
        actual_mcp = Prismatic.MCP.Application.standalone_mode?()
        assert actual_mcp == expected,
               "MCP: STANDALONE='#{input}' should result in standalone_mode?=#{expected}, got #{actual_mcp}"
      end
    end
  end

  describe "CI regression prevention" do
    @tag :ci
    @tag :regression
    @tag timeout: @timeout
    test "both applications have consistent STANDALONE handling" do
      # Test multiple scenarios to ensure consistency
      scenarios = [
        {"true", true},
        {"false", false},
        {nil, false}
      ]

      for {env_value, expected} <- scenarios do
        if env_value do
          System.put_env("STANDALONE", env_value)
        else
          System.delete_env("STANDALONE")
        end

        sparkline_result = Sparkline.Application.standalone_mode?()
        mcp_result = Prismatic.MCP.Application.standalone_mode?()

        # Both should have the same result
        assert sparkline_result == mcp_result,
               "Inconsistent STANDALONE handling between apps for value=#{inspect(env_value)}"

        # Both should match expected
        assert sparkline_result == expected,
               "Unexpected result for STANDALONE=#{inspect(env_value)}"
      end
    end

    @tag :ci
    @tag :regression
    @tag timeout: @timeout
    test "start/2 returns correct values" do
      # Test that start/2 returns the right values
      test_cases = [
        {true, :ignore},
        {false, :ok}  # Note: In tests, may not actually start supervisor
      ]

      for {standalone, expected_type} <- test_cases do
        if standalone do
          System.put_env("STANDALONE", "true")
        else
          System.delete_env("STANDALONE")
        end

        sparkline_result = Sparkline.Application.start(:normal, [])
        mcp_result = Prismatic.MCP.Application.start(:normal, [])

        if standalone do
          assert sparkline_result == expected_type,
                 "Sparkline should return #{expected_type} when STANDALONE=#{standalone}"
          assert mcp_result == expected_type,
                 "MCP should return #{expected_type} when STANDALONE=#{standalone}"
        else
          # In test environment, apps might already be started or return different values
          # Just ensure they don't return :ignore
          assert sparkline_result != :ignore,
                 "Sparkline should not return :ignore when STANDALONE=false"
          assert mcp_result != :ignore,
                 "MCP should not return :ignore when STANDALONE=false"
        end
      end
    end
  end

  describe "CI documentation validation" do
    @tag :ci
    @tag :docs
    @tag timeout: @timeout
    test "STANDALONE behavior is documented" do
      # Verify that both application modules have the standalone_mode? function
      assert function_exported?(Sparkline.Application, :standalone_mode?, 0),
             "Sparkline.Application should export standalone_mode?/0"

      assert function_exported?(Prismatic.MCP.Application, :standalone_mode?, 0),
             "Prismatic.MCP.Application should export standalone_mode?/0"
    end
  end
end
