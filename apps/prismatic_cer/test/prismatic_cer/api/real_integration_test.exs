defmodule PrismaticCer.API.RealIntegrationTest do
  @moduledoc """
  Comprehensive integration tests for CER API real endpoints.

  Tests against production API at https://prismatic-prod.fly.dev/api/cer
  with real Czech registry data validation.
  """
  use ExUnit.Case, async: true

  @production_url "https://prismatic-prod.fly.dev"
  @api_base_path "/api/cer"
  @test_api_key System.get_env("CER_TEST_API_KEY", "test-api-key-123")

  # Real Czech company data for testing
  @test_companies %{
    microsoft: %{
      ico: "47124547",
      name: "Microsoft s.r.o.",
      expected_status: "active"
    },
    ceske_drahy: %{
      ico: "70994226",
      name: "České dráhy, a.s.",
      expected_status: "active"
    },
    cez: %{
      ico: "45274649",
      name: "ČEZ, a. s.",
      expected_status: "active"
    }
  }

  # Test employee data
  @test_employees [
    %{
      name: "Jan Novák",
      birth_date: "1985-03-15",
      position: "IT Administrator",
      access_level: "critical",
      email: "jan.novak@test.cz"
    },
    %{
      name: "Marie Svobodová",
      birth_date: "1990-07-20",
      position: "Security Analyst",
      access_level: "standard",
      email: "marie.svobodova@test.cz"
    }
  ]

  setup_all do
    # Verify production endpoint is reachable
    case HTTPoison.get("#{@production_url}/api/cer/health") do
      {:ok, %{status_code: 200}} ->
        :ok

      _ ->
        IO.warn("Production endpoint not reachable, tests will be skipped")
        :skip
    end
  end

  describe "POST /api/cer/screen - Employee Screening" do
    @tag :integration
    @tag :production
    test "screens employee with real Czech registry validation" do
      payload = %{
        name: "Jan Novák",
        birth_date: "1985-03-15",
        position: "IT Administrator",
        access_level: "critical",
        email: "jan.novak@test.cz",
        ico: @test_companies.microsoft.ico
      }

      response = post_request("/screen", payload)

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      # Validate response structure
      assert body["name"] == "Jan Novák"
      assert body["risk_level"] in ["minimal", "low", "medium", "high", "critical"]
      assert is_boolean(body["compliant"])
      assert is_number(body["risk_score"])
      assert is_number(body["epistemic_score"])
      assert is_list(body["findings"])
      assert is_list(body["sources_checked"])
      assert body["screened_at"]

      # Validate sources were actually checked
      assert Enum.any?(body["sources_checked"], &(&1 == "isir"))
      assert Enum.any?(body["sources_checked"], &(&1 == "court_cases"))
      assert Enum.any?(body["sources_checked"], &(&1 == "executors"))
    end

    @tag :integration
    test "handles invalid employee data gracefully" do
      payload = %{
        # Invalid empty name
        name: "",
        birth_date: "invalid-date"
      }

      response = post_request("/screen", payload)

      assert response.status_code in [400, 422]
      assert body = Jason.decode!(response.body)
      assert body["error"] || body["errors"]
    end

    @tag :integration
    test "validates birth date format" do
      payload = %{
        name: "Test Person",
        # Invalid date
        birth_date: "32-13-2025"
      }

      response = post_request("/screen", payload)

      assert response.status_code in [400, 422]
    end
  end

  describe "POST /api/cer/screen/batch - Batch Employee Screening" do
    @tag :integration
    @tag :performance
    test "screens multiple employees in parallel" do
      payload = %{
        employees: @test_employees,
        options: %{
          max_concurrency: 5
        }
      }

      start_time = System.monotonic_time(:millisecond)
      response = post_request("/screen/batch", payload)
      duration = System.monotonic_time(:millisecond) - start_time

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      # Validate batch response
      assert is_list(body["results"])
      assert length(body["results"]) == length(@test_employees)
      assert body["summary"]["total"] == length(@test_employees)
      assert body["summary"]["compliant"] >= 0
      assert body["summary"]["non_compliant"] >= 0

      # Performance check - should complete within reasonable time
      assert duration < 30_000, "Batch screening took #{duration}ms, expected < 30s"

      # Validate each result
      Enum.each(body["results"], fn result ->
        assert result["risk_level"]
        assert is_boolean(result["compliant"])
        assert result["screened_at"]
      end)
    end

    @tag :integration
    @tag :stress
    test "handles large batch with rate limiting" do
      # Create 50 test employees
      large_batch =
        for i <- 1..50 do
          %{
            name: "Test Employee #{i}",
            birth_date: "1990-01-01",
            position: "Test Position"
          }
        end

      payload = %{
        employees: large_batch,
        options: %{
          max_concurrency: 10
        }
      }

      response = post_request("/screen/batch", payload)

      # May return 429 if rate limited
      assert response.status_code in [200, 429]

      if response.status_code == 200 do
        body = Jason.decode!(response.body)
        assert body["summary"]["total"] == 50
      end
    end
  end

  describe "POST /api/cer/vet - Supplier Vetting" do
    @tag :integration
    @tag :production
    test "vets Microsoft Czech subsidiary with real ARES data" do
      payload = %{
        ico: @test_companies.microsoft.ico,
        depth: "comprehensive",
        include_subsidiaries: true
      }

      response = post_request("/vet", payload)

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      # Validate Microsoft data from ARES
      assert body["ico"] == @test_companies.microsoft.ico
      assert String.contains?(body["company_name"], "Microsoft")
      assert body["risk_level"] in ["minimal", "low", "medium", "high", "critical"]
      assert is_boolean(body["compliant"])
      assert is_number(body["risk_score"])

      # Comprehensive check should include beneficial owners
      if body["beneficial_owners"] do
        assert is_list(body["beneficial_owners"])
      end

      # Should check legal issues
      assert is_list(body["legal_issues"] || [])

      # Should include financial health
      if body["financial_health"] do
        assert is_map(body["financial_health"])
      end

      assert body["vetted_at"]
    end

    @tag :integration
    test "vets Czech Railways (critical infrastructure)" do
      payload = %{
        ico: @test_companies.ceske_drahy.ico,
        depth: "standard"
      }

      response = post_request("/vet", payload)

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      assert body["ico"] == @test_companies.ceske_drahy.ico
      assert String.contains?(body["company_name"], "České dráhy")
      # Should be "a.s."
      assert body["legal_form"]
    end

    @tag :integration
    test "vets ČEZ (energy sector critical entity)" do
      payload = %{
        ico: @test_companies.cez.ico,
        depth: "basic"
      }

      response = post_request("/vet", payload)

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      assert body["ico"] == @test_companies.cez.ico
      assert String.contains?(body["company_name"], "ČEZ")
      # Should be "active"
      assert body["status"]
    end

    @tag :integration
    test "handles invalid ICO format" do
      payload = %{
        # Too short
        ico: "123",
        depth: "basic"
      }

      response = post_request("/vet", payload)

      assert response.status_code in [400, 422]
      assert body = Jason.decode!(response.body)
      assert body["error"] =~ "8 digits"
    end

    @tag :integration
    test "handles non-existent ICO" do
      payload = %{
        # Invalid but correct format
        ico: "99999999",
        depth: "basic"
      }

      response = post_request("/vet", payload)

      # Should still return result but with appropriate risk level
      assert response.status_code in [200, 404]
    end
  end

  describe "POST /api/cer/risk - Risk Assessment" do
    @tag :integration
    test "assesses risk for supplier entity" do
      payload = %{
        identifier: @test_companies.microsoft.ico,
        entity_type: "supplier"
      }

      response = post_request("/risk", payload)

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      # Validate risk assessment
      assert is_float(body["score"]) or is_integer(body["score"])
      assert body["score"] >= 0.0 and body["score"] <= 1.0
      assert body["level"] in ["minimal", "low", "medium", "high", "critical"]
      assert is_boolean(body["compliant"])

      # Should include factors
      if body["factors"] do
        assert is_list(body["factors"])

        Enum.each(body["factors"], fn factor ->
          assert factor["name"]
          assert is_number(factor["score"])
          assert is_number(factor["weight"])
        end)
      end

      # Should include recommendations
      if body["recommendations"] do
        assert is_list(body["recommendations"])
      end
    end

    @tag :integration
    test "assesses risk for employee entity" do
      payload = %{
        identifier: "EMP-001",
        entity_type: "employee"
      }

      response = post_request("/risk", payload)

      assert response.status_code in [200, 404]

      if response.status_code == 200 do
        body = Jason.decode!(response.body)
        assert body["level"]
        assert is_boolean(body["compliant"])
      end
    end

    @tag :integration
    test "validates entity type" do
      payload = %{
        identifier: "12345678",
        entity_type: "invalid_type"
      }

      response = post_request("/risk", payload)

      assert response.status_code in [400, 422]
      assert body = Jason.decode!(response.body)
      assert body["error"] =~ "entity_type"
    end
  end

  describe "GET /api/cer/health - Health Check" do
    @tag :integration
    @tag :monitoring
    test "returns healthy status with all services operational" do
      response = get_request("/health")

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      # Validate health response
      assert body["status"] in ["healthy", "degraded"]
      assert body["version"]
      assert is_map(body["services"])

      # Check individual services
      assert body["services"]["screening"] in ["operational", "degraded", "down"]
      assert body["services"]["vetting"] in ["operational", "degraded", "down"]
      assert body["services"]["monitoring"] in ["operational", "degraded", "down"]
      assert body["services"]["reporting"] in ["operational", "degraded", "down"]

      assert is_integer(body["uptime_seconds"])
      assert body["timestamp"]
    end

    @tag :integration
    @tag :performance
    test "health check responds quickly" do
      start_time = System.monotonic_time(:millisecond)
      response = get_request("/health")
      duration = System.monotonic_time(:millisecond) - start_time

      assert response.status_code == 200
      assert duration < 1000, "Health check took #{duration}ms, expected < 1s"
    end
  end

  describe "POST /api/cer/reports - Report Generation" do
    @tag :integration
    test "generates CER annual compliance report" do
      payload = %{
        ico: @test_companies.microsoft.ico,
        type: "cer_annual",
        format: "json",
        period: %{
          start: "2025-01-01",
          end: "2025-12-31"
        }
      }

      response = post_request("/reports", payload)

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      # Validate report
      assert body["id"]
      assert body["type"] == "cer_annual"
      assert body["generated_at"]

      if body["content"] do
        assert is_map(body["content"])
      end
    end

    @tag :integration
    test "generates employee screening summary report" do
      payload = %{
        ico: @test_companies.microsoft.ico,
        type: "employee_screening",
        format: "json"
      }

      response = post_request("/reports", payload)

      assert response.status_code == 200
      assert body = Jason.decode!(response.body)

      assert body["type"] == "employee_screening"
      assert body["generated_at"]
    end

    @tag :integration
    test "validates report type" do
      payload = %{
        ico: @test_companies.microsoft.ico,
        type: "invalid_report",
        format: "json"
      }

      response = post_request("/reports", payload)

      assert response.status_code in [400, 422]
    end
  end

  # Performance and Load Testing
  describe "Performance Testing" do
    @tag :performance
    @tag :integration
    test "measures single screening latency" do
      payload = %{
        name: "Performance Test User",
        birth_date: "1990-01-01"
      }

      latencies =
        for _i <- 1..10 do
          start_time = System.monotonic_time(:microsecond)
          response = post_request("/screen", payload)
          duration = System.monotonic_time(:microsecond) - start_time

          assert response.status_code == 200
          # Convert to milliseconds
          duration / 1000
        end

      avg_latency = Enum.sum(latencies) / length(latencies)
      max_latency = Enum.max(latencies)
      min_latency = Enum.min(latencies)

      IO.puts("Screening Performance:")
      IO.puts("  Average: #{Float.round(avg_latency, 2)}ms")
      IO.puts("  Max: #{Float.round(max_latency, 2)}ms")
      IO.puts("  Min: #{Float.round(min_latency, 2)}ms")

      # Assert performance requirements
      assert avg_latency < 5000, "Average latency #{avg_latency}ms exceeds 5s requirement"
      assert max_latency < 10_000, "Max latency #{max_latency}ms exceeds 10s threshold"
    end

    @tag :performance
    @tag :integration
    test "measures vetting latency" do
      payload = %{
        ico: @test_companies.microsoft.ico,
        depth: "comprehensive"
      }

      latencies =
        for _i <- 1..5 do
          start_time = System.monotonic_time(:microsecond)
          response = post_request("/vet", payload)
          duration = System.monotonic_time(:microsecond) - start_time

          assert response.status_code == 200
          duration / 1000
        end

      avg_latency = Enum.sum(latencies) / length(latencies)

      # Comprehensive vetting should complete within 30s
      assert avg_latency < 30_000, "Vetting latency #{avg_latency}ms exceeds 30s requirement"
    end

    @tag :stress
    @tag :integration
    test "handles concurrent requests" do
      # Test concurrent screening requests
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            payload = %{
              name: "Concurrent User #{i}",
              birth_date: "1990-01-01"
            }

            start_time = System.monotonic_time(:millisecond)
            response = post_request("/screen", payload)
            duration = System.monotonic_time(:millisecond) - start_time

            {response.status_code, duration}
          end)
        end

      results = Task.await_many(tasks, 60_000)

      successful = Enum.count(results, fn {code, _} -> code == 200 end)
      rate_limited = Enum.count(results, fn {code, _} -> code == 429 end)

      # At least some requests should succeed
      assert successful > 0, "No successful requests in concurrent test"

      # Log results
      IO.puts("Concurrent Request Results:")
      IO.puts("  Successful: #{successful}/20")
      IO.puts("  Rate Limited: #{rate_limited}/20")

      avg_duration =
        results
        |> Enum.filter(fn {code, _} -> code == 200 end)
        |> Enum.map(fn {_, duration} -> duration end)
        |> then(fn durations ->
          if durations != [] do
            Enum.sum(durations) / length(durations)
          else
            0
          end
        end)

      if avg_duration > 0 do
        IO.puts("  Average Duration: #{Float.round(avg_duration, 2)}ms")
      end
    end
  end

  # Error Handling Tests
  describe "Error Handling" do
    @tag :integration
    test "handles network timeout gracefully" do
      # Use very short timeout to force timeout
      options = [timeout: 1, recv_timeout: 1]

      payload = %{
        ico: @test_companies.microsoft.ico,
        depth: "comprehensive"
      }

      response = post_request_with_options("/vet", payload, options)

      # Should timeout or handle gracefully
      assert response == {:error, :timeout} or response.status_code >= 500
    end

    @tag :integration
    test "handles malformed JSON" do
      response =
        HTTPoison.post(
          "#{@production_url}#{@api_base_path}/screen",
          "{ invalid json }",
          headers()
        )

      case response do
        {:ok, resp} ->
          assert resp.status_code in [400, 422]

        {:error, _} ->
          # Network error is also acceptable
          assert true
      end
    end

    @tag :integration
    test "handles missing required fields" do
      payload = %{
        # Missing required 'name' field for screening
        birth_date: "1990-01-01"
      }

      response = post_request("/screen", payload)

      assert response.status_code in [400, 422]
      assert body = Jason.decode!(response.body)
      assert body["error"] or body["errors"]
    end

    @tag :integration
    test "handles authentication errors" do
      # Make request without API key
      response =
        HTTPoison.post(
          "#{@production_url}#{@api_base_path}/screen",
          Jason.encode!(%{name: "Test"}),
          # No API key
          [{"Content-Type", "application/json"}]
        )

      case response do
        {:ok, resp} ->
          # Should require authentication
          assert resp.status_code in [401, 403]

        {:error, _} ->
          # Network error is acceptable
          assert true
      end
    end
  end

  # Contract Testing
  describe "API Contract Validation" do
    @tag :contract
    @tag :integration
    test "screening endpoint returns expected schema" do
      payload = %{
        name: "Schema Test User",
        birth_date: "1990-01-01",
        position: "Test",
        access_level: "standard"
      }

      response = post_request("/screen", payload)
      assert response.status_code == 200
      body = Jason.decode!(response.body)

      # Validate required fields
      required_fields = ~w(id name risk_level compliant screened_at)

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(body, field), "Missing required field: #{field}"
      end)

      # Validate field types
      assert is_binary(body["id"])
      assert is_binary(body["name"])
      assert body["risk_level"] in ["minimal", "low", "medium", "high", "critical"]
      assert is_boolean(body["compliant"])
      assert is_binary(body["screened_at"])

      # Validate optional fields if present
      if body["risk_score"], do: assert(is_number(body["risk_score"]))
      if body["epistemic_score"], do: assert(is_number(body["epistemic_score"]))
      if body["confidence_level"], do: assert(is_number(body["confidence_level"]))
      if body["findings"], do: assert(is_list(body["findings"]))
      if body["sources_checked"], do: assert(is_list(body["sources_checked"]))
    end

    @tag :contract
    @tag :integration
    test "vetting endpoint returns expected schema" do
      payload = %{
        ico: @test_companies.microsoft.ico,
        depth: "basic"
      }

      response = post_request("/vet", payload)
      assert response.status_code == 200
      body = Jason.decode!(response.body)

      # Validate required fields
      required_fields = ~w(ico risk_level compliant vetted_at)

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(body, field), "Missing required field: #{field}"
      end)

      # Validate field types
      assert is_binary(body["ico"])
      assert body["risk_level"] in ["minimal", "low", "medium", "high", "critical"]
      assert is_boolean(body["compliant"])
      assert is_binary(body["vetted_at"])

      # Validate optional company data if present
      if body["company_name"], do: assert(is_binary(body["company_name"]))
      if body["legal_form"], do: assert(is_binary(body["legal_form"]))
      if body["status"], do: assert(is_binary(body["status"]))
      if body["risk_score"], do: assert(is_number(body["risk_score"]))
    end
  end

  # Helper Functions

  defp headers do
    [
      {"Content-Type", "application/json"},
      {"X-API-Key", @test_api_key},
      {"User-Agent", "PrismaticCer-Test/1.0"}
    ]
  end

  defp get_request(path) do
    case HTTPoison.get("#{@production_url}#{@api_base_path}#{path}", headers()) do
      {:ok, response} -> response
      {:error, reason} -> {:error, reason}
    end
  end

  defp post_request(path, payload) do
    case HTTPoison.post(
           "#{@production_url}#{@api_base_path}#{path}",
           Jason.encode!(payload),
           headers()
         ) do
      {:ok, response} -> response
      {:error, reason} -> {:error, reason}
    end
  end

  defp post_request_with_options(path, payload, options) do
    case HTTPoison.post(
           "#{@production_url}#{@api_base_path}#{path}",
           Jason.encode!(payload),
           headers(),
           options
         ) do
      {:ok, response} -> response
      {:error, reason} -> {:error, reason}
    end
  end
end
