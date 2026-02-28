defmodule PrismaticKernel.Health.DiagnosticsTest do
  use ExUnit.Case, async: false

  alias PrismaticKernel.Health.Diagnostics

  describe "diagnostics checks" do
    test "check_build returns expected result" do
      result = Diagnostics.check_build()
      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :details)
    end

    test "check_tests returns expected result" do
      result = Diagnostics.check_tests()
      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :details)
    end

    test "check_dependencies returns expected result" do
      result = Diagnostics.check_dependencies()
      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :details)
    end

    test "check_performance returns expected result" do
      result = Diagnostics.check_performance()
      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :details)
    end

    test "check_quality returns expected result" do
      result = Diagnostics.check_quality()
      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :details)
    end

    test "check_security returns expected result" do
      result = Diagnostics.check_security()
      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :details)
    end
  end
end
