defmodule PrismaticWeb.API.CerControllerUploadTest do
  @moduledoc """
  Tests for CER report upload endpoint (POST /api/cer/reports/upload).

  Tests Bearer token authentication and report creation functionality.
  """
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticCer.Repo
  alias PrismaticCer.Report
  alias PrismaticCer.Reports

  @valid_api_key "test-upload-api-key-12345"
  @upload_endpoint "/api/cer/reports/upload"

  setup do
    # Set CER_UPLOAD_API_KEY for tests
    System.put_env("CER_UPLOAD_API_KEY", @valid_api_key)

    # Clean up reports table before each test
    Repo.delete_all(Report)

    :ok
  end

  describe "POST /api/cer/reports/upload" do
    test "successfully uploads report with valid Bearer token", %{conn: conn} do
      payload = %{
        "case_id" => "20251208T182533-SUP-60779713",
        "ico" => "60779713",
        "audit_type" => "supplier_vetting",
        "depth" => "comprehensive",
        "metadata" => %{
          "risk_level" => "critical",
          "risk_score" => 0.75,
          "compliant" => false,
          "company_name" => "Example s.r.o."
        },
        "html_report" => "<html><body><h1>Test Report</h1></body></html>",
        "json_report" => %{
          "summary" => "Critical risk supplier",
          "recommendations" => ["Immediate review required"]
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_api_key}")
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      assert %{
               "status" => "success",
               "report_id" => report_id,
               "case_id" => "20251208T182533-SUP-60779713",
               "uploaded_at" => uploaded_at
             } = json_response(conn, 201)

      assert is_binary(report_id)
      assert is_binary(uploaded_at)

      # Verify report was created in database
      {:ok, report} = Reports.get_report(report_id)
      assert report.case_id == "20251208T182533-SUP-60779713"
      assert report.ico == "60779713"
      assert report.audit_type == :supplier_vetting
      assert report.depth == "comprehensive"
      assert report.metadata["risk_level"] == "critical"
    end

    test "returns 401 with missing Authorization header", %{conn: conn} do
      payload = %{
        "case_id" => "20251208T182533-SUP-60779713",
        "audit_type" => "supplier_vetting",
        "html_report" => "<html>test</html>",
        "metadata" => %{}
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      assert %{
               "status" => "error",
               "error" => "unauthorized",
               "message" => message
             } = json_response(conn, 401)

      assert message =~ "Missing Authorization header"
    end

    test "returns 401 with invalid Bearer token", %{conn: conn} do
      payload = %{
        "case_id" => "20251208T182533-SUP-60779713",
        "audit_type" => "supplier_vetting",
        "html_report" => "<html>test</html>",
        "metadata" => %{}
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer invalid-token")
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      assert %{
               "status" => "error",
               "error" => "unauthorized",
               "message" => "Invalid API key"
             } = json_response(conn, 401)
    end

    test "returns 401 with malformed Authorization header", %{conn: conn} do
      payload = %{
        "case_id" => "20251208T182533-SUP-60779713",
        "audit_type" => "supplier_vetting",
        "html_report" => "<html>test</html>",
        "metadata" => %{}
      }

      conn =
        conn
        |> put_req_header("authorization", "Basic dGVzdDp0ZXN0")
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      assert %{
               "status" => "error",
               "error" => "unauthorized",
               "message" => message
             } = json_response(conn, 401)

      assert message =~ "Invalid Authorization format"
    end

    test "returns 400 with missing required fields", %{conn: conn} do
      payload = %{
        "ico" => "60779713",
        "depth" => "comprehensive"
        # Missing: case_id, audit_type, html_report, metadata
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_api_key}")
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      # Fallback controller returns 400 for validation errors
      response = json_response(conn, 400)
      assert response["error"] =~ "Missing required fields"
    end

    test "returns 422 for duplicate case_id", %{conn: conn} do
      # Create first report
      {:ok, _report} =
        Reports.create_report(%{
          case_id: "20251208T182533-SUP-12345678",
          ico: "12345678",
          audit_type: :supplier_vetting,
          html_report: "<html>existing</html>",
          metadata: %{}
        })

      # Try to upload duplicate
      payload = %{
        "case_id" => "20251208T182533-SUP-12345678",
        "ico" => "87654321",
        "audit_type" => "supplier_vetting",
        "html_report" => "<html>duplicate</html>",
        "metadata" => %{}
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_api_key}")
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      # Should return 422 due to unique constraint
      assert json_response(conn, 422)
    end

    test "accepts case-insensitive Bearer token", %{conn: conn} do
      payload = %{
        "case_id" => "20251208T182533-SUP-60779713",
        "audit_type" => "supplier_vetting",
        "html_report" => "<html>test</html>",
        "metadata" => %{}
      }

      # Test lowercase "bearer"
      conn =
        conn
        |> put_req_header("authorization", "bearer #{@valid_api_key}")
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      assert %{"status" => "success"} = json_response(conn, 201)
    end

    test "accepts minimal valid payload", %{conn: conn} do
      payload = %{
        "case_id" => "20251208T182533-EMP-12345678",
        "audit_type" => "employee_screening",
        "html_report" => "<html>minimal report</html>",
        "metadata" => %{}
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_api_key}")
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      assert %{
               "status" => "success",
               "report_id" => report_id,
               "case_id" => "20251208T182533-EMP-12345678"
             } = json_response(conn, 201)

      # Verify report created with minimal fields
      {:ok, report} = Reports.get_report(report_id)
      assert report.case_id == "20251208T182533-EMP-12345678"
      assert report.audit_type == :employee_screening
      assert is_nil(report.ico)
      assert is_nil(report.depth)
      assert is_nil(report.json_report)
    end

    test "accepts employee_screening audit type", %{conn: conn} do
      payload = %{
        "case_id" => "20251208T182533-EMP-99999999",
        "audit_type" => "employee_screening",
        "html_report" => "<html>employee screening report</html>",
        "metadata" => %{
          "name" => "Jan Novak",
          "risk_level" => "low",
          "compliant" => true
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{@valid_api_key}")
        |> put_req_header("content-type", "application/json")
        |> post(@upload_endpoint, payload)

      assert %{"status" => "success"} = json_response(conn, 201)
    end
  end
end
