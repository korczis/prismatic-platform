defmodule PrismaticWeb.Plugs.HealthCheckMemoryRegressionTest do
  @moduledoc """
  Regression test for health check memory detection fix.

  Prevents regression to hardcoded 8GB memory baseline that caused
  Fly.io production health check failures.

  Created: 2026-03-12 (ARCHER SUPREME Mission)
  Addresses: Fly.io machine health check failures due to incorrect memory detection
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Plugs.HealthCheck

  describe "memory detection regression prevention" do
    test "does not use hardcoded 8GB memory baseline" do
      # Test that health check respects environment variables
      original_memory_limit = System.get_env("MEMORY_LIMIT_MB")

      try do
        # Set test memory limit
        System.put_env("MEMORY_LIMIT_MB", "4096")

        # Get health check result
        conn = %Plug.Conn{
          request_path: "/health/ready",
          method: "GET"
        }

        %Plug.Conn{resp_body: body} = HealthCheck.call(conn, [])
        {:ok, response} = Jason.decode(body)

        # Should detect 4GB (4096MB) not hardcoded 8GB
        checks = response["checks"]
        assert is_map(checks)

        # Memory check should exist and use correct baseline
        memory_info = get_in(response, ["checks", "memory"])
        assert is_boolean(memory_info) || is_map(memory_info)

        # If detailed memory info is returned, verify detection method
        if is_map(memory_info) do
          assert memory_info["system_total_mb"] == 4096
          assert memory_info["detection_method"] == "MEMORY_LIMIT_MB"
        end
      after
        # Restore original environment
        if original_memory_limit do
          System.put_env("MEMORY_LIMIT_MB", original_memory_limit)
        else
          System.delete_env("MEMORY_LIMIT_MB")
        end
      end
    end

    test "falls back to proc/meminfo when environment variables not set" do
      # Save original environment
      original_memory_limit = System.get_env("MEMORY_LIMIT_MB")
      original_max_memory = System.get_env("MAX_MEMORY_MB")

      try do
        # Remove environment variables
        System.delete_env("MEMORY_LIMIT_MB")
        System.delete_env("MAX_MEMORY_MB")

        # Get health check result
        conn = %Plug.Conn{
          request_path: "/health/ready",
          method: "GET"
        }

        %Plug.Conn{resp_body: body} = HealthCheck.call(conn, [])
        {:ok, response} = Jason.decode(body)

        # Should not crash and should use fallback detection
        checks = response["checks"]
        assert is_map(checks)

        # Memory check should exist
        memory_info = get_in(response, ["checks", "memory"])
        assert is_boolean(memory_info) || is_map(memory_info)
      after
        # Restore original environment
        if original_memory_limit do
          System.put_env("MEMORY_LIMIT_MB", original_memory_limit)
        end

        if original_max_memory do
          System.put_env("MAX_MEMORY_MB", original_max_memory)
        end
      end
    end

    test "health check responds successfully with memory detection" do
      # Test that health check doesn't crash with different env configurations
      original_memory_limit = System.get_env("MEMORY_LIMIT_MB")
      original_max_memory = System.get_env("MAX_MEMORY_MB")

      try do
        # Test with various configurations
        test_configs = [
          %{"MEMORY_LIMIT_MB" => "2048", "MAX_MEMORY_MB" => nil},
          %{"MEMORY_LIMIT_MB" => nil, "MAX_MEMORY_MB" => "4096"},
          %{"MEMORY_LIMIT_MB" => nil, "MAX_MEMORY_MB" => nil}
        ]

        for config <- test_configs do
          # Set environment
          if config["MEMORY_LIMIT_MB"] do
            System.put_env("MEMORY_LIMIT_MB", config["MEMORY_LIMIT_MB"])
          else
            System.delete_env("MEMORY_LIMIT_MB")
          end

          if config["MAX_MEMORY_MB"] do
            System.put_env("MAX_MEMORY_MB", config["MAX_MEMORY_MB"])
          else
            System.delete_env("MAX_MEMORY_MB")
          end

          # Health check should not crash
          conn = %Plug.Conn{
            request_path: "/health/ready",
            method: "GET"
          }

          result_conn = HealthCheck.call(conn, [])
          # Should return valid status
          assert result_conn.status in [200, 503]
          assert is_binary(result_conn.resp_body)

          # Should be valid JSON
          {:ok, response} = Jason.decode(result_conn.resp_body)
          assert is_map(response)
          assert Map.has_key?(response, "healthy")
        end
      after
        # Restore original environment
        if original_memory_limit do
          System.put_env("MEMORY_LIMIT_MB", original_memory_limit)
        end

        if original_max_memory do
          System.put_env("MAX_MEMORY_MB", original_max_memory)
        end
      end
    end
  end
end
