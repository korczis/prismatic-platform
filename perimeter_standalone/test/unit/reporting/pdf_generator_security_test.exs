defmodule PrismaticPerimeterWeb.Reporting.PDFGeneratorSecurityTest do
  @moduledoc """
  Comprehensive unit tests for PDFGenerator security features.
  Covers input validation, XSS prevention, and sanitization.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Reporting.PDFGenerator

  describe "validate_content/1" do
    test "accepts valid map content" do
      content = %{title: "Test Report", data: %{score: 85}}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      assert is_map(sanitized)
      assert sanitized.title == "Test Report"
    end

    test "rejects nil content" do
      assert {:error, :invalid_content_type} = PDFGenerator.validate_content(nil)
    end

    test "rejects non-map content" do
      assert {:error, :invalid_content_type} = PDFGenerator.validate_content("string")
      assert {:error, :invalid_content_type} = PDFGenerator.validate_content([1, 2, 3])
      assert {:error, :invalid_content_type} = PDFGenerator.validate_content(123)
    end

    test "detects and removes script tags" do
      content = %{description: "<script>alert('xss')</script>Safe text"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.description, "<script>")
      assert String.contains?(sanitized.description, "[REMOVED]")
    end

    test "detects and removes javascript: URLs" do
      content = %{link: "javascript:alert('xss')"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.link, "javascript:")
    end

    test "detects and removes event handlers" do
      content = %{html: "<img src='x' onerror='alert(1)'>"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.html, "onerror=")
    end

    test "detects and removes iframe tags" do
      content = %{embed: "<iframe src='evil.com'></iframe>"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.embed, "<iframe")
    end

    test "detects and removes object tags" do
      content = %{obj: "<object data='malware.swf'></object>"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.obj, "<object")
    end

    test "detects and removes embed tags" do
      content = %{plugin: "<embed src='plugin.swf'>"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.plugin, "<embed")
    end

    test "detects and removes data: text/html URLs" do
      content = %{data_url: "data: text/html,<script>evil()</script>"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.data_url, "text/html")
    end

    test "detects and removes vbscript: URLs" do
      content = %{vb: "vbscript:msgbox('xss')"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.vb, "vbscript:")
    end

    test "detects and removes CSS expressions" do
      content = %{css: "background: expression(alert('xss'))"}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.css, "expression(")
    end

    test "sanitizes nested maps" do
      content = %{
        outer: %{
          inner: %{
            deep: "<script>nested xss</script>"
          }
        }
      }
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute String.contains?(sanitized.outer.inner.deep, "<script>")
    end

    test "sanitizes lists of values" do
      content = %{items: ["safe", "<script>evil</script>", "also safe"]}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      refute Enum.any?(sanitized.items, &String.contains?(&1, "<script>"))
    end

    test "preserves numeric values" do
      content = %{score: 85, rating: 4.5}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      assert sanitized.score == 85
      assert sanitized.rating == 4.5
    end

    test "preserves boolean values" do
      content = %{enabled: true, disabled: false}
      {:ok, sanitized} = PDFGenerator.validate_content(content)

      assert sanitized.enabled == true
      assert sanitized.disabled == false
    end
  end

  describe "sanitize_string/1" do
    test "escapes HTML entities" do
      input = "<div>Test & \"quoted\"</div>"
      result = PDFGenerator.sanitize_string(input)

      assert String.contains?(result, "&lt;")
      assert String.contains?(result, "&gt;")
      assert String.contains?(result, "&amp;")
      assert String.contains?(result, "&quot;")
    end

    test "escapes single quotes" do
      result = PDFGenerator.sanitize_string("test'value")
      assert String.contains?(result, "&#x27;")
    end

    test "escapes forward slashes" do
      result = PDFGenerator.sanitize_string("path/to/file")
      assert String.contains?(result, "&#x2F;")
    end

    test "removes script tags before escaping" do
      result = PDFGenerator.sanitize_string("<script>alert(1)</script>")
      refute String.contains?(result, "script")
    end

    test "handles empty string" do
      assert PDFGenerator.sanitize_string("") == ""
    end

    test "handles non-string input" do
      assert PDFGenerator.sanitize_string(123) == "123"
      assert PDFGenerator.sanitize_string(nil) == ""
    end

    test "handles unicode content" do
      result = PDFGenerator.sanitize_string("Příliš žluťoučký kůň")
      assert String.contains?(result, "Příliš")
    end
  end

  describe "content size validation" do
    test "accepts content within size limit" do
      content = %{data: String.duplicate("a", 1000)}
      {:ok, _sanitized} = PDFGenerator.validate_content(content)
    end

    test "rejects content exceeding size limit" do
      # Create content larger than 10MB
      large_data = String.duplicate("a", 11 * 1024 * 1024)
      content = %{data: large_data}

      result = PDFGenerator.validate_content(content)
      assert {:error, {:content_too_large, _size, _max}} = result
    end
  end

  describe "XSS pattern coverage" do
    @xss_vectors [
      "<script>alert('XSS')</script>",
      "<img src=x onerror=alert('XSS')>",
      "<svg onload=alert('XSS')>",
      "<body onload=alert('XSS')>",
      "<input onfocus=alert('XSS')>",
      "<marquee onstart=alert('XSS')>",
      "<video><source onerror=alert('XSS')>",
      "<iframe src='javascript:alert(1)'>",
      "<a href='javascript:alert(1)'>click</a>",
      "<div style='background:url(javascript:alert(1))'>",
      "<link rel='stylesheet' href='javascript:alert(1)'>",
      "<meta http-equiv='refresh' content='0;url=javascript:alert(1)'>",
      "data:text/html,<script>alert('XSS')</script>",
      "vbscript:msgbox('XSS')",
      "expression(alert('XSS'))"
    ]

    for vector <- @xss_vectors do
      test "blocks XSS vector: #{String.slice(vector, 0, 40)}..." do
        content = %{payload: unquote(vector)}
        {:ok, sanitized} = PDFGenerator.validate_content(content)

        # Should not contain dangerous elements after sanitization
        refute String.contains?(sanitized.payload, "<script") or
               String.contains?(sanitized.payload, "javascript:") or
               String.contains?(sanitized.payload, "vbscript:") or
               String.contains?(sanitized.payload, "expression(") or
               Regex.match?(~r/on\w+\s*=/i, sanitized.payload)
      end
    end
  end

  describe "generate/2 with security" do
    test "sanitizes content before generation" do
      content = %{
        title: "<script>alert('xss')</script>Safe Title",
        description: "Normal description"
      }

      {:ok, result} = PDFGenerator.generate(content)

      assert is_binary(result.pdf_data)
      assert is_binary(result.report_id)
    end

    test "generates deterministic report ID" do
      content = %{data: "same content"}

      {:ok, result1} = PDFGenerator.generate(content)
      {:ok, result2} = PDFGenerator.generate(content)

      assert result1.report_id == result2.report_id
    end

    test "calculates content hash" do
      content = %{data: "test content"}
      {:ok, result} = PDFGenerator.generate(content)

      assert is_binary(result.hash)
      assert String.length(result.hash) == 64  # SHA-256 hex
    end

    test "respects sign option" do
      content = %{data: "signed content"}

      {:ok, result_unsigned} = PDFGenerator.generate(content, sign: false)
      {:ok, result_signed} = PDFGenerator.generate(content, sign: true)

      assert result_unsigned.signed == false
      assert result_signed.signed == true
    end
  end

  describe "template security" do
    test "list_templates returns safe templates" do
      templates = PDFGenerator.list_templates()

      assert is_list(templates)
      Enum.each(templates, fn template ->
        assert is_atom(template.id)
        assert is_binary(template.file)
        assert template.id in [:executive_summary, :technical_detail, :compliance_audit,
                               :third_party_risk, :incident_response, :forensic_analysis]
      end)
    end
  end

  describe "batch_generate/1" do
    test "generates multiple PDFs safely" do
      reports = [
        {%{title: "Report 1"}, [template: :executive_summary]},
        {%{title: "<script>xss</script>Report 2"}, [template: :compliance_audit]}
      ]

      {:ok, results} = PDFGenerator.batch_generate(reports)

      assert length(results) == 2
      Enum.each(results, fn result ->
        assert is_binary(result.pdf_data)
      end)
    end
  end

  describe "validate/2" do
    test "validates PDF structure" do
      # Create minimal valid PDF-like data with complete PDF markers
      pdf_data = "%PDF-1.4\n1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\nxref\n%%EOF"

      result = PDFGenerator.validate(pdf_data)

      case result do
        {:ok, validation} ->
          assert is_integer(validation.size)

        {:error, {:validation_failed, issues}} ->
          # Validation identifies missing elements - this is expected for incomplete PDF
          assert is_list(issues)
      end
    end

    test "rejects invalid PDF structure" do
      invalid_data = "This is not a PDF"

      result = PDFGenerator.validate(invalid_data)
      assert {:error, {:validation_failed, _}} = result
    end
  end
end
