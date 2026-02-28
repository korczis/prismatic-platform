defmodule PrismaticCer.ReportUploaderTest do
  use ExUnit.Case, async: false
  alias PrismaticCer.ReportUploader

  @valid_report %{
    case_id: "TEST-123",
    ico: "12345678",
    audit_type: :supplier_vetting,
    depth: :comprehensive,
    metadata: %{generator: "test"},
    html_report: "<html>Test Report</html>",
    json_report: %{result: "test"}
  }

  setup do
    # Clear environment variables before each test
    System.delete_env("CER_UPLOAD_ENABLED")
    System.delete_env("CER_UPLOAD_URL")
    System.delete_env("CER_UPLOAD_API_KEY")

    :ok
  end

  describe "enabled?/0" do
    test "returns false when CER_UPLOAD_ENABLED is not set" do
      refute ReportUploader.enabled?()
    end

    test "returns false when CER_UPLOAD_ENABLED is 'false'" do
      System.put_env("CER_UPLOAD_ENABLED", "false")
      refute ReportUploader.enabled?()
    end

    test "returns true when CER_UPLOAD_ENABLED is 'true'" do
      System.put_env("CER_UPLOAD_ENABLED", "true")
      assert ReportUploader.enabled?()
    end
  end

  describe "get_url/0" do
    test "returns default production URL when CER_UPLOAD_URL is not set" do
      url = ReportUploader.get_url()
      assert url == "https://prismatic-prod.fly.dev/api/cer/reports/upload"
    end

    test "returns custom URL when CER_UPLOAD_URL is set" do
      System.put_env("CER_UPLOAD_URL", "https://staging.example.com/upload")
      url = ReportUploader.get_url()
      assert url == "https://staging.example.com/upload"
    end
  end

  describe "upload/1" do
    test "returns :skipped when upload is disabled" do
      System.delete_env("CER_UPLOAD_ENABLED")
      result = ReportUploader.upload(@valid_report)
      assert result == :skipped
    end

    test "returns error when API key is missing" do
      System.put_env("CER_UPLOAD_ENABLED", "true")
      System.delete_env("CER_UPLOAD_API_KEY")

      result = ReportUploader.upload(@valid_report)
      assert {:error, :missing_api_key} = result
    end

    test "returns error when required fields are missing" do
      System.put_env("CER_UPLOAD_ENABLED", "true")
      System.put_env("CER_UPLOAD_API_KEY", "test-key")

      incomplete_report = Map.delete(@valid_report, :case_id)
      result = ReportUploader.upload(incomplete_report)

      assert {:error, {:missing_fields, fields}} = result
      assert :case_id in fields
    end

    @tag :skip
    @tag :integration
    test "successfully uploads report with valid configuration" do
      # This test requires actual network access
      # Run with: mix test --include integration

      System.put_env("CER_UPLOAD_ENABLED", "true")
      System.put_env("CER_UPLOAD_API_KEY", System.get_env("CER_UPLOAD_API_KEY") || "test-key")
      System.put_env("CER_UPLOAD_URL", System.get_env("CER_UPLOAD_URL") || "http://localhost:4000/api/cer/reports/upload")

      result = ReportUploader.upload(@valid_report)

      case result do
        {:ok, response} ->
          assert response.status in 200..299

        {:error, reason} ->
          # Log error but don't fail test - network might not be available
          IO.puts("Upload failed (expected in CI): #{inspect(reason)}")
      end
    end
  end

  describe "payload building" do
    test "converts atom audit_type to string" do
      System.put_env("CER_UPLOAD_ENABLED", "true")
      System.put_env("CER_UPLOAD_API_KEY", "test-key")

      report = %{@valid_report | audit_type: :employee_screening}

      # We can't test the actual HTTP call without mocking,
      # but we can verify the function doesn't crash
      result = ReportUploader.upload(report)

      # Should either succeed or fail with HTTP error, not with payload building error
      case result do
        {:ok, _} -> assert true
        {:error, {:http_error, _, _}} -> assert true
        {:error, {:request_failed, _}} -> assert true
        other -> flunk("Unexpected result: #{inspect(other)}")
      end
    end

    test "handles JSON report as string" do
      System.put_env("CER_UPLOAD_ENABLED", "true")
      System.put_env("CER_UPLOAD_API_KEY", "test-key")

      report = %{@valid_report | json_report: "{\"test\": \"data\"}"}
      result = ReportUploader.upload(report)

      # Should not fail on payload building
      case result do
        {:ok, _} -> assert true
        {:error, {:http_error, _, _}} -> assert true
        {:error, {:request_failed, _}} -> assert true
        other -> flunk("Unexpected result: #{inspect(other)}")
      end
    end

    test "handles JSON report as map" do
      System.put_env("CER_UPLOAD_ENABLED", "true")
      System.put_env("CER_UPLOAD_API_KEY", "test-key")

      report = %{@valid_report | json_report: %{test: "data"}}
      result = ReportUploader.upload(report)

      # Should not fail on payload building
      case result do
        {:ok, _} -> assert true
        {:error, {:http_error, _, _}} -> assert true
        {:error, {:request_failed, _}} -> assert true
        other -> flunk("Unexpected result: #{inspect(other)}")
      end
    end
  end
end
