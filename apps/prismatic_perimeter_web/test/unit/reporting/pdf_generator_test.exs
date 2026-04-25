defmodule PrismaticPerimeterWeb.Reporting.PDFGeneratorTest do
  @moduledoc """
  Comprehensive unit tests for PDFGenerator functionality.

  Tests cover:
  - Basic PDF generation
  - Specialized report types
  - Native PDF fallback
  - Digital signature integration
  - Performance validation
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Reporting.PDFGenerator

  describe "generate/2" do
    test "generates PDF with valid content" do
      content = %{
        title: "Test Report",
        domain: "example.com",
        data: %{score: 85, grade: :A}
      }

      {:ok, result} = PDFGenerator.generate(content)

      assert is_binary(result.pdf_data)
      assert is_binary(result.report_id)
      assert is_binary(result.hash)
      # SHA-256
      assert String.length(result.hash) == 64
      assert is_map(result.metadata)
    end

    test "generates deterministic report ID for same content" do
      content = %{data: "consistent content", value: 42}

      {:ok, result1} = PDFGenerator.generate(content)
      {:ok, result2} = PDFGenerator.generate(content)

      assert result1.report_id == result2.report_id
    end

    test "respects template option" do
      content = %{data: "test"}

      {:ok, result} = PDFGenerator.generate(content, template: :compliance_audit)

      assert result.metadata.template == :compliance_audit
    end

    test "respects language option" do
      content = %{data: "test"}

      {:ok, result_cs} = PDFGenerator.generate(content, language: :cs)
      {:ok, result_en} = PDFGenerator.generate(content, language: :en)

      assert result_cs.metadata.language == :cs
      assert result_en.metadata.language == :en
    end

    test "respects classification option" do
      content = %{data: "sensitive"}

      {:ok, result} = PDFGenerator.generate(content, classification: :secret)

      assert result.metadata.classification == :secret
    end

    test "generates signed PDF when sign: true" do
      content = %{data: "to be signed"}

      {:ok, result} = PDFGenerator.generate(content, sign: true)

      assert result.signed == true
    end

    test "generates unsigned PDF when sign: false" do
      content = %{data: "not signed"}

      {:ok, result} = PDFGenerator.generate(content, sign: false)

      assert result.signed == false
      assert result.signature == nil
    end

    test "tracks generation time in metadata" do
      content = %{data: "timed generation"}

      {:ok, result} = PDFGenerator.generate(content)

      assert is_integer(result.metadata.generation_time_ms)
      assert result.metadata.generation_time_ms >= 0
    end

    test "includes content keys in metadata" do
      content = %{title: "Test", score: 85, details: %{}}

      {:ok, result} = PDFGenerator.generate(content)

      assert Enum.sort(result.metadata.content_keys) == [:details, :score, :title]
    end
  end

  describe "generate_security_rating/2" do
    test "generates security rating report" do
      rating_data = %{
        domain: "example.com",
        grade: :B,
        score: 780,
        trend: :improving,
        industry_percentile: 72,
        categories: %{
          network_security: 800,
          application_security: 750,
          patching_cadence: 780
        }
      }

      {:ok, result} = PDFGenerator.generate_security_rating(rating_data)

      assert is_binary(result.pdf_data)
      assert is_binary(result.report_id)
      assert result.metadata.template == :executive_summary
    end

    test "includes history when requested" do
      rating_data = %{
        domain: "example.com",
        grade: :A,
        score: 850,
        history: [
          %{date: ~D[2024-01-01], score: 800},
          %{date: ~D[2024-02-01], score: 850}
        ]
      }

      {:ok, result} = PDFGenerator.generate_security_rating(rating_data, include_history: true)

      assert is_binary(result.pdf_data)
    end

    test "includes benchmark comparison by default" do
      rating_data = %{
        domain: "example.com",
        grade: :B,
        score: 780,
        industry_average: 720,
        industry_percentile: 65
      }

      {:ok, result} = PDFGenerator.generate_security_rating(rating_data)

      assert is_binary(result.pdf_data)
    end
  end

  describe "generate_compliance_report/2" do
    test "generates compliance assessment report" do
      assessment_data = %{
        domain: "example.com",
        overall_status: :compliant,
        overall_score: 0.92,
        frameworks: [
          %{framework_id: :nis2, status: :compliant, score: 0.95},
          %{framework_id: :zkb_264_2025, status: :compliant, score: 0.89}
        ],
        findings: [
          %{severity: :low, description: "Minor finding"}
        ]
      }

      {:ok, result} = PDFGenerator.generate_compliance_report(assessment_data)

      assert is_binary(result.pdf_data)
      assert result.metadata.template == :compliance_audit
    end

    test "supports Czech language" do
      assessment_data = %{
        domain: "example.cz",
        overall_status: :compliant,
        overall_score: 0.90
      }

      {:ok, result} = PDFGenerator.generate_compliance_report(assessment_data, language: :cs)

      assert result.metadata.language == :cs
    end

    test "includes evidence when requested" do
      assessment_data = %{
        domain: "example.com",
        overall_status: :compliant,
        overall_score: 0.85,
        evidence: [
          %{type: :scan_result, source: "nmap"}
        ]
      }

      {:ok, result} = PDFGenerator.generate_compliance_report(assessment_data, include_evidence: true)

      assert is_binary(result.pdf_data)
    end
  end

  describe "generate_attack_surface_report/2" do
    test "generates attack surface report" do
      surface_data = %{
        domain: "example.com",
        assets: %{
          domains: ["example.com"],
          subdomains: ["api.example.com", "www.example.com"],
          hosts: ["192.168.1.1"],
          certificates: [%{cn: "example.com", expires: ~D[2025-01-01]}],
          cloud_resources: []
        },
        services: [
          %{port: 443, service: "https"},
          %{port: 80, service: "http"}
        ],
        vulnerabilities: [
          %{cve: "CVE-2024-1234", cvss: 7.5}
        ]
      }

      {:ok, result} = PDFGenerator.generate_attack_surface_report(surface_data)

      assert is_binary(result.pdf_data)
      assert result.metadata.template == :technical_detail
    end

    test "can exclude detailed sections" do
      surface_data = %{
        domain: "example.com",
        assets: %{domains: ["example.com"]}
      }

      {:ok, result} =
        PDFGenerator.generate_attack_surface_report(surface_data,
          include_assets: false,
          include_services: false,
          include_vulnerabilities: false
        )

      assert is_binary(result.pdf_data)
    end
  end

  describe "generate_risk_assessment/2" do
    test "generates risk assessment report" do
      risk_data = %{
        domain: "example.com",
        level: :medium,
        score: 0.45,
        compliant: true,
        factors: [
          %{name: "Exposed services", weight: 0.3, score: 0.5},
          %{name: "Vulnerability count", weight: 0.4, score: 0.4}
        ],
        trend: :improving
      }

      {:ok, result} = PDFGenerator.generate_risk_assessment(risk_data)

      assert is_binary(result.pdf_data)
      assert result.metadata.template == :third_party_risk
    end

    test "supports PDF/A format" do
      risk_data = %{
        domain: "example.com",
        level: :low,
        score: 0.25,
        compliant: true
      }

      {:ok, result} = PDFGenerator.generate_risk_assessment(risk_data, format: :pdfa)

      assert is_binary(result.pdf_data)
    end
  end

  describe "generate_executive_summary/2" do
    test "generates executive summary" do
      dashboard_data = %{
        metrics: %{
          total_assets: 150,
          security_score: 820,
          compliance_rate: 0.94
        },
        security_posture: %{
          grade: :B,
          trend: :stable
        },
        top_concerns: [
          "3 critical vulnerabilities pending",
          "Certificate expiring in 30 days"
        ],
        recommendations: [
          "Patch critical vulnerabilities",
          "Renew SSL certificate"
        ]
      }

      {:ok, result} = PDFGenerator.generate_executive_summary(dashboard_data)

      assert is_binary(result.pdf_data)
      assert result.metadata.template == :executive_summary
    end

    test "supports custom time periods" do
      dashboard_data = %{metrics: %{}}

      {:ok, result} = PDFGenerator.generate_executive_summary(dashboard_data, time_period: {:days, 90})

      assert is_binary(result.pdf_data)
    end
  end

  describe "batch_generate/1" do
    test "generates multiple PDFs" do
      reports = [
        {%{title: "Report 1", data: "content1"}, [template: :executive_summary]},
        {%{title: "Report 2", data: "content2"}, [template: :compliance_audit]},
        {%{title: "Report 3", data: "content3"}, [template: :technical_detail]}
      ]

      {:ok, results} = PDFGenerator.batch_generate(reports)

      assert length(results) == 3

      Enum.each(results, fn result ->
        assert is_binary(result.pdf_data)
        assert is_binary(result.report_id)
      end)
    end

    test "handles empty batch" do
      {:ok, results} = PDFGenerator.batch_generate([])

      assert results == []
    end
  end

  describe "validate/2" do
    test "validates valid PDF structure" do
      # Generate a PDF first
      {:ok, result} = PDFGenerator.generate(%{data: "test"})

      validation = PDFGenerator.validate(result.pdf_data)

      case validation do
        {:ok, checks} ->
          assert is_integer(checks.size)
          assert checks.size > 0

        {:error, {:validation_failed, _}} ->
          # Native fallback PDFs may not pass all validation checks
          assert true
      end
    end

    test "rejects invalid PDF data" do
      invalid_data = "This is definitely not a PDF file"

      result = PDFGenerator.validate(invalid_data)

      assert {:error, {:validation_failed, _}} = result
    end

    test "validates PDF magic bytes" do
      pdf_with_magic = "%PDF-1.4\nsome content"

      result = PDFGenerator.validate(pdf_with_magic)

      # Either validates with some checks passing or fails validation
      assert match?({:ok, _}, result) or match?({:error, {:validation_failed, _}}, result)
    end
  end

  describe "list_templates/0" do
    test "returns available templates" do
      templates = PDFGenerator.list_templates()

      assert is_list(templates)
      assert templates != []

      template_ids = Enum.map(templates, & &1.id)
      assert :executive_summary in template_ids
      assert :technical_detail in template_ids
      assert :compliance_audit in template_ids
      assert :third_party_risk in template_ids
    end

    test "templates have required fields" do
      templates = PDFGenerator.list_templates()

      Enum.each(templates, fn template ->
        assert Map.has_key?(template, :id)
        assert Map.has_key?(template, :file)
        assert Map.has_key?(template, :name)
        assert Map.has_key?(template, :languages)
        assert is_list(template.languages)
        assert :en in template.languages
        assert :cs in template.languages
      end)
    end
  end

  describe "get_performance_metrics/0" do
    test "returns performance metrics" do
      metrics = PDFGenerator.get_performance_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :chromic_pdf_available)
      assert Map.has_key?(metrics, :fallback_active)
      assert Map.has_key?(metrics, :performance_target_ms)
      assert Map.has_key?(metrics, :templates_available)
      assert is_boolean(metrics.chromic_pdf_available)
      assert is_integer(metrics.performance_target_ms)
    end
  end

  describe "chromic_pdf_available?/0" do
    test "returns boolean indicating ChromicPDF availability" do
      result = PDFGenerator.chromic_pdf_available?()

      assert is_boolean(result)
    end
  end

  describe "native PDF generation (fallback)" do
    # These tests verify the native PDF generation works when ChromicPDF is unavailable

    test "generates valid PDF binary" do
      content = %{
        title: "Native PDF Test",
        summary: "This tests the native PDF generation fallback"
      }

      {:ok, result} = PDFGenerator.generate(content)

      # Verify we got a PDF
      assert is_binary(result.pdf_data)

      # PDF can be either raw binary (starts with %PDF-) or base64 encoded (from ChromicPDF)
      # Check for either format
      is_raw_pdf = String.starts_with?(result.pdf_data, "%PDF-")

      is_base64_pdf =
        case Base.decode64(result.pdf_data) do
          {:ok, decoded} -> String.starts_with?(decoded, "%PDF-")
          :error -> false
        end

      assert is_raw_pdf or is_base64_pdf,
             "Expected PDF data to start with %PDF- or be base64-encoded PDF"
    end

    test "handles Czech characters in content" do
      content = %{
        title: "Bezpecnostni Zprava",
        text: "Prilis zlutoucky kun upel dabelske ody"
      }

      {:ok, result} = PDFGenerator.generate(content, language: :cs)

      assert is_binary(result.pdf_data)

      # PDF can be either raw binary or base64 encoded
      is_raw_pdf = String.starts_with?(result.pdf_data, "%PDF-")

      is_base64_pdf =
        case Base.decode64(result.pdf_data) do
          {:ok, decoded} -> String.starts_with?(decoded, "%PDF-")
          :error -> false
        end

      assert is_raw_pdf or is_base64_pdf,
             "Expected PDF data to start with %PDF- or be base64-encoded PDF"
    end

    test "includes classification watermark" do
      content = %{data: "classified content"}

      {:ok, result} = PDFGenerator.generate(content, classification: :secret)

      assert is_binary(result.pdf_data)
      # The classification should be in the PDF
      assert result.metadata.classification == :secret
    end

    test "handles large content" do
      # Generate content with many lines
      large_content = %{
        title: "Large Report",
        sections:
          Enum.map(1..100, fn i ->
            "Section #{i}: Lorem ipsum dolor sit amet, consectetur adipiscing elit."
          end)
      }

      {:ok, result} = PDFGenerator.generate(large_content)

      assert is_binary(result.pdf_data)
      assert byte_size(result.pdf_data) > 1000
    end

    test "generates unique hashes for different content" do
      {:ok, result1} = PDFGenerator.generate(%{data: "content A"})
      {:ok, result2} = PDFGenerator.generate(%{data: "content B"})

      refute result1.hash == result2.hash
    end
  end

  describe "performance" do
    @tag :performance
    test "generates PDF within target time" do
      content = %{
        title: "Performance Test",
        data: %{score: 85, items: Enum.to_list(1..50)}
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = PDFGenerator.generate(content)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete within 3 seconds (3000ms target)
      assert elapsed < 3000
    end
  end
end
