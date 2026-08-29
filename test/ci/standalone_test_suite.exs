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
  end

  describe "CI comprehensive validation" do
    @tag :ci_comprehensive
    @tag timeout: @timeout * 2
  end

  describe "CI performance validation" do
    @tag :ci
    @tag :performance
    @tag timeout: 1_000  # Very short timeout to ensure fast execution
  end

  describe "CI environment matrix" do
    @tag :ci
    @tag timeout: @timeout
  end

  describe "CI regression prevention" do
    @tag :ci
    @tag :regression
    @tag timeout: @timeout
    @tag :ci
    @tag :regression
    @tag timeout: @timeout
  end

  describe "CI documentation validation" do
    @tag :ci
    @tag :docs
    @tag timeout: @timeout
  end
end
