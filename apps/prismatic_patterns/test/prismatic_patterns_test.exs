defmodule PrismaticPatternsTest do
  use ExUnit.Case, async: true
  doctest PrismaticPatterns

  describe "version/0" do
    test "returns version string" do
      version = PrismaticPatterns.version()
      assert is_binary(version)
      assert version != "unknown"
    end
  end

  describe "health_check/0" do
    test "returns health status" do
      assert {:ok, checks} = PrismaticPatterns.health_check()
      assert is_map(checks)
      assert Map.has_key?(checks, :application)
      assert Map.has_key?(checks, :patterns)
      assert Map.has_key?(checks, :dependencies)
    end

    test "all health checks pass" do
      assert {:ok, checks} = PrismaticPatterns.health_check()
      assert checks.application == :ok
      assert checks.patterns == :ok
      assert checks.dependencies == :ok
    end
  end
end
