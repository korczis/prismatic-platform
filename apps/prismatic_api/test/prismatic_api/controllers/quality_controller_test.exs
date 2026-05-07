defmodule PrismaticApi.Controllers.QualityControllerTest do
  use PrismaticApiWeb.ConnCase, async: false
  use ExUnit.Case, async: false

  import Jason
  import Mock

  describe "mutations_real/2" do
    test "returns real mutation score data when command succeeds", %{conn: conn} do
      # Mock successful mix quality.gates command
      with_mock(System, [:passthrough],
        cmd: fn
          "mix", ["quality.gates", "--json"], _opts ->
            {mock_quality_gates_output(), 0}
        end
      ) do
        conn = get(conn, "/api/v1/quality/mutations_real")

        assert json_response(conn, 200) = %{
                 "ok" => true,
                 "data" => data,
                 "metadata" => metadata
               }

        # Verify data structure
        assert is_number(data["platform_average"])
        assert is_number(data["compliance_rate"])
        assert is_list(data["modules"])
        assert is_map(data["thresholds"])
        assert data["total_modules"] > 0

        # Verify metadata
        assert metadata["endpoint"] == "quality/mutations_real"
        assert metadata["data_source"] == "mix quality.gates --json"
        assert is_number(metadata["response_time_ms"])

        # Verify module structure
        if not Enum.empty?(data["modules"]) do
          module = List.first(data["modules"])
          assert is_binary(module["name"])
          assert is_number(module["score"])
          assert module["criticality"] in ["critical", "core", "standard", "utility"]
          assert module["compliance"] in ["compliant", "warning", "violation"]
        end
      end
    end

    test "returns fallback data when command fails", %{conn: conn} do
      # Mock failed mix quality.gates command
      with_mock(System, [:passthrough],
        cmd: fn
          "mix", ["quality.gates", "--json"], _opts ->
            {"Command failed: No such file or directory", 127}
        end
      ) do
        conn = get(conn, "/api/v1/quality/mutations_real")

        assert json_response(conn, 500) = %{
                 "ok" => false,
                 "error" => _error,
                 "code" => "QUALITY_DATA_ERROR",
                 "fallback_data" => fallback_data,
                 "metadata" => metadata
               }

        # Verify fallback data structure
        assert is_number(fallback_data["platform_average"])
        assert is_list(fallback_data["modules"])
        assert metadata["data_source"] == "fallback (command failed)"
      end
    end

    test "handles JSON parsing errors gracefully", %{conn: conn} do
      # Mock command with invalid JSON output
      with_mock(System, [:passthrough],
        cmd: fn
          "mix", ["quality.gates", "--json"], _opts ->
            {"invalid json output {", 0}
        end
      ) do
        conn = get(conn, "/api/v1/quality/mutations_real")

        assert json_response(conn, 500) = %{
                 "ok" => false,
                 "code" => "QUALITY_DATA_ERROR"
               }
      end
    end

    test "returns fallback data when no real data available", %{conn: conn} do
      # Don't mock anything - should return fallback data
      conn = get(conn, "/api/v1/quality/mutations_real")

      # Should return error with fallback data
      response = json_response(conn, 500)
      assert response["ok"] == false
      assert response["code"] == "QUALITY_DATA_ERROR"
      assert Map.has_key?(response, "fallback_data")

      # Verify fallback data structure
      fallback = response["fallback_data"]
      assert is_number(fallback["platform_average"])
      assert is_list(fallback["modules"])
      assert not Enum.empty?(fallback["modules"])
    end
  end

  describe "coverage_real/2" do
    test "returns coverage data when available", %{conn: conn} do
      # Mock successful coverage command
      with_mock(System, [:passthrough],
        cmd: fn
          "mix", ["test", "--cover", "--export-coverage", "default"], _opts ->
            {"Coverage analysis complete", 0}
        end
      ) do
        with_mock(File, [:passthrough],
          read: fn path ->
            if String.contains?(path, "excoveralls.json") do
              {:ok, mock_coverage_output()}
            else
              {:error, :enoent}
            end
          end
        ) do
          conn = get(conn, "/api/v1/quality/coverage_real")

          assert json_response(conn, 200) = %{
                   "ok" => true,
                   "data" => data,
                   "metadata" => metadata
                 }

          # Verify coverage data structure
          assert is_number(data["overall_coverage"])
          assert is_number(data["line_coverage"])
          assert is_list(data["apps"])
          assert metadata["data_source"] == "ExCoveralls analysis"
        end
      end
    end

    test "falls back to quality DNA analysis when coveralls fails", %{conn: conn} do
      # Mock failed coverage command
      with_mock(System, [:passthrough],
        cmd: fn
          "mix", ["test", "--cover", "--export-coverage", "default"], _opts ->
            {"Coverage command failed", 1}
        end
      ) do
        with_mock(File, [:passthrough],
          exists?: fn path ->
            String.contains?(path, "apps")
          end,
          ls!: fn _path ->
            ["prismatic", "prismatic_web", "prismatic_api"]
          end,
          read: fn path ->
            if String.contains?(path, "quality-dna") do
              {:ok, "{\"test_coverage\": 89.5}"}
            else
              {:error, :enoent}
            end
          end
        ) do
          conn = get(conn, "/api/v1/quality/coverage_real")

          assert json_response(conn, 200) = %{
                   "ok" => true,
                   "data" => data
                 }

          # Should have calculated coverage from quality DNA
          assert is_number(data["overall_coverage"])
          assert not Enum.empty?(data["apps"])
        end
      end
    end
  end

  describe "dna_evolution/2" do
    test "returns DNA evolution data", %{conn: conn} do
      # Mock SEADF status command
      with_mock(System, [:passthrough],
        cmd: fn
          "mix", ["seadf", "status"], _opts ->
            {"Generation: 19\nFitness: 0.9995\nTrend: improving", 0}
        end
      ) do
        conn = get(conn, "/api/v1/quality/dna_evolution")

        assert json_response(conn, 200) = %{
                 "ok" => true,
                 "data" => data,
                 "metadata" => metadata
               }

        # Verify DNA evolution structure
        assert data["current_generation"] == 19
        assert is_number(data["current_score"])
        assert data["evolution_trend"] in [:improving, :stable, :declining, :apex]
        assert is_list(data["generations"])
        assert is_map(data["components"])
        assert is_map(data["platform_stats"])

        assert metadata["data_source"] == "Quality DNA files + SEADF evolution"
      end
    end

    test "handles SEADF command failure gracefully", %{conn: conn} do
      # Mock failed SEADF command
      with_mock(System, [:passthrough],
        cmd: fn
          "mix", ["seadf", "status"], _opts ->
            {"Command not found", 127}
        end
      ) do
        conn = get(conn, "/api/v1/quality/dna_evolution")

        # Should still return 200 with fallback data
        assert json_response(conn, 200) = %{
                 "ok" => true,
                 "data" => data
               }

        # Verify fallback values
        assert data["current_generation"] == 19
        assert data["current_score"] == 0.9995
      end
    end
  end

  describe "performance requirements" do
    test "mutations_real responds within SLA", %{conn: conn} do
      start_time = System.monotonic_time(:microsecond)

      conn = get(conn, "/api/v1/quality/mutations_real")

      duration = System.monotonic_time(:microsecond) - start_time
      duration_ms = duration / 1000

      # Should respond within 100ms SLA (allowing extra time for test environment)
      assert duration_ms < 500

      # Endpoint may return 200 or 500, but should have response_time_ms
      response_data = json_response(conn, :any)
      metadata_duration = response_data["metadata"]["response_time_ms"]
      assert is_number(metadata_duration)
    end

    test "all endpoints have proper caching headers", %{conn: conn} do
      endpoints = [
        "/api/v1/quality/mutations_real",
        "/api/v1/quality/coverage_real",
        "/api/v1/quality/dna_evolution"
      ]

      for endpoint <- endpoints do
        conn = get(build_conn(), endpoint)

        # Should have cache-control header
        cache_header = get_resp_header(conn, "cache-control")
        assert cache_header != []
        assert String.contains?(List.first(cache_header), "max-age=")
      end
    end
  end

  describe "error handling" do
    test "handles system command exceptions", %{conn: conn} do
      # Mock System.cmd to raise an exception
      with_mock(System, [:passthrough],
        cmd: fn _, _, _ ->
          raise "System command failed"
        end
      ) do
        conn = get(conn, "/api/v1/quality/mutations_real")

        assert json_response(conn, 500) = %{
                 "ok" => false,
                 "code" => "QUALITY_DATA_ERROR",
                 "fallback_data" => _fallback
               }
      end
    end
  end

  describe "data consistency" do
    test "mutation data structure is consistent", %{conn: conn} do
      conn = get(conn, "/api/v1/quality/mutations_real")

      # May return error status, but should have consistent structure
      response = json_response(conn, :any)

      if response["ok"] do
        data = response["data"]
        verify_mutation_data_structure(data)
      else
        # Should have fallback data with same structure
        fallback_data = response["fallback_data"]
        verify_mutation_data_structure(fallback_data)
      end
    end

    test "coverage data includes app breakdown", %{conn: conn} do
      conn = get(conn, "/api/v1/quality/coverage_real")

      response = json_response(conn, :any)

      if response["ok"] do
        data = response["data"]
        verify_coverage_data_structure(data)
      else
        fallback_data = response["fallback_data"]
        verify_coverage_data_structure(fallback_data)
      end
    end
  end

  # Helper functions for verifying data structure

  defp verify_mutation_data_structure(data) do
    # Verify required fields exist
    required_fields = [
      "platform_average",
      "compliance_rate",
      "modules",
      "thresholds",
      "timestamp",
      "total_modules"
    ]

    for field <- required_fields do
      assert Map.has_key?(data, field), "Missing required field: #{field}"
    end

    # Verify thresholds structure
    thresholds = data["thresholds"]
    assert thresholds["critical"] == 100.0
    assert thresholds["core"] >= 90.0
    assert thresholds["standard"] >= 80.0
    assert thresholds["utility"] >= 70.0

    # Verify modules structure
    if not Enum.empty?(data["modules"]) do
      module = List.first(data["modules"])
      assert is_binary(module["name"])
      assert is_number(module["score"])
      assert module["criticality"] in ["critical", "core", "standard", "utility"]
      assert module["compliance"] in ["compliant", "warning", "violation"]
    end
  end

  defp verify_coverage_data_structure(data) do
    # Should have apps array
    assert is_list(data["apps"])

    # Each app should have required fields
    if not Enum.empty?(data["apps"]) do
      app = List.first(data["apps"])
      required_app_fields = ["name", "coverage", "files_count", "total_lines", "covered_lines"]

      for field <- required_app_fields do
        assert Map.has_key?(app, field), "Missing app field: #{field}"
      end
    end
  end

  # Helper functions for mocking data

  defp mock_quality_gates_output do
    %{
      "modules" => [
        %{
          "name" => "Prismatic.Core",
          "score" => 94.5,
          "criticality" => "critical",
          "killed" => 47,
          "survived" => 3,
          "total" => 50
        },
        %{
          "name" => "PrismaticWeb.Controllers",
          "score" => 89.2,
          "criticality" => "core",
          "killed" => 123,
          "survived" => 15,
          "total" => 138
        },
        %{
          "name" => "PrismaticAPI.Utils",
          "score" => 86.7,
          "criticality" => "standard",
          "killed" => 67,
          "survived" => 10,
          "total" => 77
        }
      ]
    }
    |> encode!()
  end

  defp mock_coverage_output do
    %{
      "coverage" => 91.5,
      "lines" => %{"covered_percent" => 93.2},
      "branches" => %{"covered_percent" => 87.8},
      "functions" => %{"covered_percent" => 94.1},
      "source_files" => [
        %{
          "name" => "apps/prismatic/lib/prismatic/core.ex",
          "lines" => 156,
          "covered_lines" => 148
        },
        %{
          "name" => "apps/prismatic_web/lib/prismatic_web/router.ex",
          "lines" => 89,
          "covered_lines" => 82
        }
      ]
    }
    |> encode!()
  end
end
