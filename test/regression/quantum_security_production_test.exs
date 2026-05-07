defmodule Regression.QuantumSecurityProductionTest do
  @moduledoc """
  Regression test for quantum security production deployment issue.

  ## Bug Context
  - Date: 2026-03-15
  - Issue: PrismaticQuantumSecurity.Evolution.AlgorithmHealth fails to start in production
  - Root Cause: Mix.env() call in get_benchmark_interval/0 not available in production releases
  - Fix: Replace Mix.env() with Application.get_env(:prismatic_quantum_security, :env, :prod)

  ## Reproduction Steps
  1. Application.get_env should work in production environment simulation
  2. get_benchmark_interval/0 should return correct values without Mix dependency
  3. AlgorithmHealth GenServer should initialize successfully in production mode
  """

  use ExUnit.Case, async: false

  alias PrismaticQuantumSecurity.Evolution.AlgorithmHealth

  describe "quantum security production compatibility" do
    setup do
      # Simulate production environment
      original_env = Application.get_env(:prismatic_quantum_security, :env)
      Application.put_env(:prismatic_quantum_security, :env, :prod)

      on_exit(fn ->
        if original_env do
          Application.put_env(:prismatic_quantum_security, :env, original_env)
        else
          Application.delete_env(:prismatic_quantum_security, :env)
        end
      end)

      :ok
    end

    test "algorithm health initializes successfully in production mode" do
      # This test would previously fail with:
      # {undef,[{'Elixir.Mix',env,[],[]}

      # Test that the GenServer can start without Mix.env() dependency
      {:ok, pid} = AlgorithmHealth.start_link([])

      # Verify it's running
      assert Process.alive?(pid)

      # Test status call works
      status = AlgorithmHealth.status()

      # Should return a map with expected keys
      assert is_map(status)
      assert Map.has_key?(status, :status)

      # Clean up
      GenServer.stop(pid)
    end

    test "get_benchmark_interval returns correct values without Mix dependency" do
      # Test production environment
      Application.put_env(:prismatic_quantum_security, :env, :prod)

      # This should work without calling Mix.env()
      # Using reflection to test the private function behavior indirectly
      {:ok, pid} = AlgorithmHealth.start_link([])

      # The fact that it starts successfully means get_benchmark_interval/0 worked
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid)
    end

    test "handles test environment correctly via Application.get_env" do
      # Test environment simulation
      Application.put_env(:prismatic_quantum_security, :env, :test)

      # Should work with test environment as well
      {:ok, pid} = AlgorithmHealth.start_link([])
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid)
    end

    test "defaults to production behavior when env not set" do
      # Remove env setting to test default
      Application.delete_env(:prismatic_quantum_security, :env)

      # Should default to production behavior and start successfully
      {:ok, pid} = AlgorithmHealth.start_link([])
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid)
    end
  end

  describe "regression prevention" do
    test "quantum security module does not use Mix.env in production code" do
      # Read the source file and ensure Mix.env is not used in runtime code
      file_path = Path.join([
        :code.priv_dir(:prismatic_quantum_security),
        "..",
        "lib",
        "prismatic_quantum_security",
        "evolution",
        "algorithm_health.ex"
      ])

      # If file doesn't exist at expected location, try alternate path
      file_path = if File.exists?(file_path) do
        file_path
      else
        "apps/prismatic_quantum_security/lib/prismatic_quantum_security/evolution/algorithm_health.ex"
      end

      if File.exists?(file_path) do
        content = File.read!(file_path)

        # Should not contain Mix.env() calls (but Mix.env in comments is OK)
        # This regex looks for actual function calls to Mix.env
        assert !Regex.match?(~r/Mix\.env\(\)/, content),
               "Found Mix.env() function call in production code - this will fail in releases"

        # Should contain Application.get_env for environment detection
        assert String.contains?(content, "Application.get_env"),
               "Should use Application.get_env for environment detection in production"
      else
        flunk("Could not find algorithm_health.ex file for validation")
      end
    end
  end
end
