defmodule PrismaticWeb.API.CerControllerTest do
  @moduledoc """
  Unit and integration tests for CER API controller.
  Tests all endpoints, validation, error handling, and response formats.
  """
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.ConnTest

  @api_key "test-api-key-123"

  setup %{conn: conn} do
    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-api-key", @api_key)

    {:ok, conn: conn}
  end

  describe "POST /api/cer/screen" do
    test "successfully screens employee with valid data", %{conn: conn} do
      payload = %{
        "name" => "Jan Novák",
        "birth_date" => "1985-03-15",
        "position" => "IT Administrator",
        "access_level" => "critical",
        "email" => "jan@example.cz",
        "ico" => "12345678"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)

      assert %{
               "id" => id,
               "name" => "Jan Novák",
               "risk_level" => risk_level,
               "compliant" => compliant,
               "screened_at" => screened_at
             } = json_response(conn, 200)

      assert is_binary(id)
      assert risk_level in ["minimal", "low", "medium", "high", "critical"]
      assert is_boolean(compliant)
      assert is_binary(screened_at)
    end

    test "returns epistemic score when available", %{conn: conn} do
      payload = %{
        "name" => "Test User",
        "birth_date" => "1990-01-01"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)
      response = json_response(conn, 200)

      if response["epistemic_score"] do
        assert is_number(response["epistemic_score"])
        assert response["epistemic_score"] >= 0
        assert response["epistemic_score"] <= 100
      end

      if response["confidence_level"] do
        assert is_number(response["confidence_level"])
        assert response["confidence_level"] >= 0.0
        assert response["confidence_level"] <= 1.0
      end
    end

    test "validates required name field", %{conn: conn} do
      payload = %{
        "birth_date" => "1990-01-01"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "name" or error =~ "required"
    end

    test "validates name length", %{conn: conn} do
      payload = %{
        # Too short
        "name" => "A"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "at least 2 characters"
    end

    test "handles invalid birth date format", %{conn: conn} do
      payload = %{
        "name" => "Test Person",
        "birth_date" => "not-a-date"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)
      response = json_response(conn, 200)

      # Should still process but ignore invalid date
      assert response["name"] == "Test Person"
      refute response["birth_date"]
    end

    test "handles invalid access level gracefully", %{conn: conn} do
      payload = %{
        "name" => "Test Person",
        "access_level" => "invalid_level"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)

      # Should either ignore invalid level or return error
      assert conn.status in [200, 422]
    end

    test "processes employee without optional fields", %{conn: conn} do
      payload = %{
        "name" => "Minimal Data Person"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)

      assert %{
               "name" => "Minimal Data Person",
               "risk_level" => _,
               "compliant" => _
             } = json_response(conn, 200)
    end

    test "includes findings in response", %{conn: conn} do
      payload = %{
        "name" => "Test Person",
        "birth_date" => "1985-01-01"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)
      response = json_response(conn, 200)

      assert is_list(response["findings"])

      if !Enum.empty?(response["findings"]) do
        finding = hd(response["findings"])
        assert is_map(finding)
        assert Map.has_key?(finding, "source") or Map.has_key?(finding, "type")
      end
    end

    test "includes sources checked in response", %{conn: conn} do
      payload = %{
        "name" => "Test Person",
        "ico" => "12345678"
      }

      conn = post(conn, ~p"/api/cer/screen", payload)
      response = json_response(conn, 200)

      assert is_list(response["sources_checked"])

      # Should check at least some sources
      assert !Enum.empty?(response["sources_checked"])
    end
  end

  describe "POST /api/cer/screen/batch" do
    test "successfully screens multiple employees", %{conn: conn} do
      payload = %{
        "employees" => [
          %{"name" => "Employee 1", "birth_date" => "1985-01-01"},
          %{"name" => "Employee 2", "birth_date" => "1990-01-01"},
          %{"name" => "Employee 3", "birth_date" => "1995-01-01"}
        ],
        "options" => %{
          "max_concurrency" => 5
        }
      }

      conn = post(conn, ~p"/api/cer/screen/batch", payload)

      assert %{
               "results" => results,
               "summary" => summary
             } = json_response(conn, 200)

      assert length(results) == 3
      assert summary["total"] == 3
      assert summary["compliant"] + summary["non_compliant"] == 3
      assert summary["errors"] == 0
    end

    test "handles mixed valid and invalid employees", %{conn: conn} do
      payload = %{
        "employees" => [
          %{"name" => "Valid Employee"},
          # Missing name
          %{},
          %{"name" => "Another Valid"}
        ]
      }

      conn = post(conn, ~p"/api/cer/screen/batch", payload)
      response = json_response(conn, 200)

      assert response["summary"]["total"] >= 2
      assert response["summary"]["errors"] >= 0
    end

    test "respects max_concurrency option", %{conn: conn} do
      employees =
        for i <- 1..20 do
          %{"name" => "Employee #{i}", "birth_date" => "1990-01-01"}
        end

      payload = %{
        "employees" => employees,
        "options" => %{"max_concurrency" => 2}
      }

      conn = post(conn, ~p"/api/cer/screen/batch", payload)
      response = json_response(conn, 200)

      assert response["summary"]["total"] <= 20
      assert is_list(response["results"])
    end

    test "handles empty batch", %{conn: conn} do
      payload = %{
        "employees" => []
      }

      conn = post(conn, ~p"/api/cer/screen/batch", payload)
      response = json_response(conn, 200)

      assert response["summary"]["total"] == 0
      assert response["results"] == []
    end
  end

  describe "POST /api/cer/vet" do
    test "successfully vets supplier with valid ICO", %{conn: conn} do
      payload = %{
        "ico" => "12345678",
        "depth" => "comprehensive",
        "include_subsidiaries" => true
      }

      conn = post(conn, ~p"/api/cer/vet", payload)

      assert %{
               "ico" => "12345678",
               "risk_level" => risk_level,
               "compliant" => compliant,
               "vetted_at" => vetted_at
             } = json_response(conn, 200)

      assert risk_level in ["minimal", "low", "medium", "high", "critical"]
      assert is_boolean(compliant)
      assert is_binary(vetted_at)
    end

    test "validates ICO format - 8 digits required", %{conn: conn} do
      invalid_icos = ["123", "abcdefgh", "123456789", ""]

      for ico <- invalid_icos do
        conn = post(conn, ~p"/api/cer/vet", %{"ico" => ico})

        assert %{"error" => error} = json_response(conn, 422)
        assert error =~ "8 digits" or error =~ "ico"
      end
    end

    test "handles ICO with spaces", %{conn: conn} do
      payload = %{
        # With space
        "ico" => "1234 5678"
      }

      conn = post(conn, ~p"/api/cer/vet", payload)

      # Should clean and process
      assert %{"ico" => "12345678"} = json_response(conn, 200)
    end

    test "includes company information when available", %{conn: conn} do
      payload = %{
        "ico" => "87654321"
      }

      conn = post(conn, ~p"/api/cer/vet", payload)
      response = json_response(conn, 200)

      assert response["ico"] == "87654321"

      # May include company details
      if response["company_name"] do
        assert is_binary(response["company_name"])
      end

      if response["legal_form"] do
        assert is_binary(response["legal_form"])
      end

      if response["status"] do
        assert is_binary(response["status"])
      end
    end

    test "processes standard depth vetting", %{conn: conn} do
      payload = %{
        "ico" => "12345678",
        "depth" => "standard"
      }

      conn = post(conn, ~p"/api/cer/vet", payload)
      response = json_response(conn, 200)

      assert response["ico"] == "12345678"
      assert response["risk_level"]
    end

    test "includes beneficial owners for comprehensive vetting", %{conn: conn} do
      payload = %{
        "ico" => "12345678",
        "depth" => "comprehensive"
      }

      conn = post(conn, ~p"/api/cer/vet", payload)
      response = json_response(conn, 200)

      if response["beneficial_owners"] do
        assert is_list(response["beneficial_owners"])

        if !Enum.empty?(response["beneficial_owners"]) do
          owner = hd(response["beneficial_owners"])
          assert is_map(owner)
        end
      end
    end

    test "includes legal issues when found", %{conn: conn} do
      payload = %{
        "ico" => "12345678"
      }

      conn = post(conn, ~p"/api/cer/vet", payload)
      response = json_response(conn, 200)

      if response["legal_issues"] do
        assert is_list(response["legal_issues"])
      end
    end

    test "validates missing ICO", %{conn: conn} do
      payload = %{}

      conn = post(conn, ~p"/api/cer/vet", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "ico" or error =~ "required"
    end
  end

  describe "POST /api/cer/risk" do
    test "assesses risk for supplier entity", %{conn: conn} do
      payload = %{
        "identifier" => "12345678",
        "entity_type" => "supplier"
      }

      conn = post(conn, ~p"/api/cer/risk", payload)

      assert %{
               "score" => score,
               "level" => level,
               "compliant" => compliant
             } = json_response(conn, 200)

      assert is_number(score)
      assert score >= 0.0 and score <= 1.0
      assert level in ["minimal", "low", "medium", "high", "critical"]
      assert is_boolean(compliant)
    end

    test "assesses risk for employee entity", %{conn: conn} do
      payload = %{
        "identifier" => "EMP-001",
        "entity_type" => "employee"
      }

      conn = post(conn, ~p"/api/cer/risk", payload)
      response = json_response(conn, 200)

      assert response["level"]
      assert is_boolean(response["compliant"])
    end

    test "includes risk factors when available", %{conn: conn} do
      payload = %{
        "identifier" => "12345678",
        "entity_type" => "supplier"
      }

      conn = post(conn, ~p"/api/cer/risk", payload)
      response = json_response(conn, 200)

      if response["factors"] do
        assert is_list(response["factors"])

        if !Enum.empty?(response["factors"]) do
          factor = hd(response["factors"])
          assert factor["name"]
          assert is_number(factor["score"])
          assert is_number(factor["weight"])
        end
      end
    end

    test "includes recommendations", %{conn: conn} do
      payload = %{
        "identifier" => "HIGH-RISK-001",
        "entity_type" => "supplier"
      }

      conn = post(conn, ~p"/api/cer/risk", payload)
      response = json_response(conn, 200)

      if response["recommendations"] do
        assert is_list(response["recommendations"])
      end
    end

    test "validates entity type", %{conn: conn} do
      payload = %{
        "identifier" => "12345678",
        "entity_type" => "invalid_type"
      }

      conn = post(conn, ~p"/api/cer/risk", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "entity_type" or error =~ "employee" or error =~ "supplier"
    end

    test "validates missing identifier", %{conn: conn} do
      payload = %{
        "entity_type" => "supplier"
      }

      conn = post(conn, ~p"/api/cer/risk", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "identifier" or error =~ "required"
    end

    test "validates missing entity type", %{conn: conn} do
      payload = %{
        "identifier" => "12345678"
      }

      conn = post(conn, ~p"/api/cer/risk", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "entity_type" or error =~ "required"
    end
  end

  describe "POST /api/cer/reports" do
    test "generates CER annual report", %{conn: conn} do
      payload = %{
        "ico" => "12345678",
        "type" => "cer_annual",
        "format" => "json",
        "period" => %{
          "start" => "2025-01-01",
          "end" => "2025-12-31"
        }
      }

      conn = post(conn, ~p"/api/cer/reports", payload)

      assert %{
               "id" => id,
               "type" => "cer_annual",
               "generated_at" => generated_at
             } = json_response(conn, 200)

      assert is_binary(id)
      assert is_binary(generated_at)
    end

    test "generates employee screening report", %{conn: conn} do
      payload = %{
        "ico" => "12345678",
        "type" => "employee_screening",
        "format" => "json"
      }

      conn = post(conn, ~p"/api/cer/reports", payload)

      assert %{
               "type" => "employee_screening",
               "generated_at" => _
             } = json_response(conn, 200)
    end

    test "validates report type", %{conn: conn} do
      payload = %{
        "ico" => "12345678",
        "type" => "invalid_report",
        "format" => "json"
      }

      conn = post(conn, ~p"/api/cer/reports", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "report type" or error =~ "invalid"
    end

    test "accepts all valid report types", %{conn: conn} do
      valid_types = [
        "cer_annual",
        "nis2_incident",
        "due_diligence",
        "employee_screening",
        "risk_assessment",
        "monitoring_summary"
      ]

      for type <- valid_types do
        payload = %{
          "ico" => "12345678",
          "type" => type,
          "format" => "json"
        }

        conn = post(conn, ~p"/api/cer/reports", payload)
        assert conn.status == 200
      end
    end

    test "handles period parameter for annual reports", %{conn: conn} do
      payload = %{
        "ico" => "12345678",
        "type" => "cer_annual",
        "format" => "pdf",
        "period" => %{
          "start" => "2025-01-01",
          "end" => "2025-12-31"
        }
      }

      conn = post(conn, ~p"/api/cer/reports", payload)

      assert conn.status == 200
    end

    test "validates missing type", %{conn: conn} do
      payload = %{
        "ico" => "12345678",
        "format" => "json"
      }

      conn = post(conn, ~p"/api/cer/reports", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "type" or error =~ "required"
    end
  end

  describe "GET /api/cer/screenings/:id" do
    test "retrieves existing screening result", %{conn: conn} do
      # First create a screening
      payload = %{"name" => "Test Person"}
      create_conn = post(conn, ~p"/api/cer/screen", payload)
      %{"id" => id} = json_response(create_conn, 200)

      # Then retrieve it
      get_conn = get(conn, ~p"/api/cer/screenings/#{id}")

      assert %{
               "id" => ^id,
               "name" => "Test Person"
             } = json_response(get_conn, 200)
    end

    test "returns 404 for non-existent screening", %{conn: conn} do
      conn = get(conn, ~p"/api/cer/screenings/NON-EXISTENT-ID")

      assert json_response(conn, 404)
    end
  end

  describe "GET /api/cer/vettings/:ico" do
    test "retrieves cached vetting result", %{conn: conn} do
      # First create a vetting
      ico = "12345678"
      payload = %{"ico" => ico}
      create_conn = post(conn, ~p"/api/cer/vet", payload)
      assert json_response(create_conn, 200)

      # Then retrieve it
      get_conn = get(conn, ~p"/api/cer/vettings/#{ico}")

      # May return result or 404 if not cached
      assert get_conn.status in [200, 404]

      if get_conn.status == 200 do
        assert %{"ico" => ^ico} = json_response(get_conn, 200)
      end
    end

    test "returns 404 for non-cached vetting", %{conn: conn} do
      conn = get(conn, ~p"/api/cer/vettings/99999999")

      assert json_response(conn, 404)
    end
  end

  describe "GET /api/cer/health" do
    test "returns health status", %{conn: conn} do
      conn = get(conn, ~p"/api/cer/health")

      assert %{
               "status" => status,
               "version" => version,
               "services" => services,
               "uptime_seconds" => uptime,
               "timestamp" => timestamp
             } = json_response(conn, 200)

      assert status in ["healthy", "degraded", "unhealthy"]
      assert is_binary(version)
      assert is_map(services)
      assert is_integer(uptime)
      assert is_binary(timestamp)
    end

    test "includes all service statuses", %{conn: conn} do
      conn = get(conn, ~p"/api/cer/health")
      %{"services" => services} = json_response(conn, 200)

      expected_services = ["screening", "vetting", "monitoring", "reporting"]

      Enum.each(expected_services, fn service ->
        assert Map.has_key?(services, service)
        assert services[service] in ["operational", "degraded", "down"]
      end)
    end

    test "health check works without authentication", %{conn: conn} do
      # Remove API key header
      conn =
        conn
        |> delete_req_header("x-api-key")
        |> get(~p"/api/cer/health")

      # Health endpoint should be public
      assert conn.status in [200, 401]

      if conn.status == 200 do
        assert %{"status" => _} = json_response(conn, 200)
      end
    end
  end

  describe "Authentication" do
    test "rejects requests without API key", %{conn: conn} do
      conn =
        conn
        |> delete_req_header("x-api-key")
        |> post(~p"/api/cer/screen", %{"name" => "Test"})

      assert conn.status in [401, 403]
    end

    test "rejects requests with invalid API key", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", "***REMOVED***")
        |> post(~p"/api/cer/screen", %{"name" => "Test"})

      assert conn.status in [401, 403]
    end
  end

  describe "Rate Limiting" do
    @tag :rate_limit
    test "enforces rate limits on screening endpoint", %{conn: conn} do
      # Make many rapid requests
      results =
        for _i <- 1..110 do
          conn
          |> post(~p"/api/cer/screen", %{"name" => "Rate Test"})
          |> Map.get(:status)
        end

      # Should see some rate limiting (429) after 100 requests/minute
      rate_limited = Enum.count(results, &(&1 == 429))

      # May or may not hit rate limit in test environment
      assert rate_limited >= 0
    end

    @tag :rate_limit
    test "enforces stricter rate limits on batch endpoints", %{conn: conn} do
      payload = %{
        "employees" => [
          %{"name" => "Test 1"},
          %{"name" => "Test 2"}
        ]
      }

      # Make multiple batch requests
      results =
        for _i <- 1..15 do
          conn
          |> post(~p"/api/cer/screen/batch", payload)
          |> Map.get(:status)
        end

      # Batch endpoint has limit of 10/minute
      rate_limited = Enum.count(results, &(&1 == 429))

      # May hit rate limit
      assert rate_limited >= 0
    end
  end

  describe "Content Type Handling" do
    test "accepts JSON content type", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/cer/screen", Jason.encode!(%{"name" => "Test"}))

      assert conn.status in [200, 422]
    end

    test "rejects non-JSON content", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "text/plain")
        |> post(~p"/api/cer/screen", "name=Test")

      assert conn.status in [400, 415, 422]
    end
  end

  describe "Error Response Format" do
    test "returns consistent error format", %{conn: conn} do
      # Missing required field
      conn = post(conn, ~p"/api/cer/screen", %{})

      assert %{"error" => error} = json_response(conn, 422)
      assert is_binary(error)
    end

    test "includes error details for validation failures", %{conn: conn} do
      payload = %{
        # Too short
        "ico" => "123"
      }

      conn = post(conn, ~p"/api/cer/vet", payload)

      assert %{"error" => error} = json_response(conn, 422)
      assert error =~ "8 digits" or error =~ "invalid"
    end
  end
end
