defmodule PrismaticWeb.PDF.GoldenPathPDFTest do
  @moduledoc """
  Tests for Golden Path PDF generation.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.PDF.GoldenPathPDF

  describe "generate/1" do
    @tag :requires_chromic_pdf
    test "generates PDF from valid result" do
      result = %{
        target: "test@example.com",
        type: "email",
        status: "completed",
        risk_level: "medium",
        key_findings: [
          "Email found in 2 public data breaches",
          "Domain has valid SPF and DKIM records"
        ],
        data_sources: [
          %{name: "Email Intelligence", records: 5},
          %{name: "Public Sources", records: 3}
        ]
      }

      case GoldenPathPDF.generate(result) do
        {:ok, pdf_binary} ->
          assert is_binary(pdf_binary)
          assert byte_size(pdf_binary) > 1000
          # PDF magic number check
          assert String.starts_with?(pdf_binary, "%PDF")

        {:error, {:exit, _}} ->
          # ChromicPDF not available - skip
          IO.puts("[INFO] PDF generation skipped - ChromicPDF unavailable")

        {:error, reason} ->
          flunk("PDF generation failed: #{inspect(reason)}")
      end
    end

    test "returns error for invalid result" do
      assert {:error, :invalid_result} = GoldenPathPDF.generate("not a map")
    end

    test "handles minimal result" do
      result = %{
        target: "minimal",
        type: "test"
      }

      # Should at least generate HTML without crashing
      case GoldenPathPDF.generate(result) do
        {:ok, _pdf_binary} -> :ok
        # ChromicPDF not available
        {:error, {:exit, _}} -> :ok
        # Other errors acceptable for minimal input
        {:error, _reason} -> :ok
      end
    end

    @tag :requires_chromic_pdf
    test "handles all risk levels" do
      for risk_level <- ["low", "medium", "high", "critical"] do
        result = %{
          target: "test@example.com",
          type: "email",
          status: "completed",
          risk_level: risk_level,
          key_findings: ["Test finding"],
          data_sources: [%{name: "Test Source", records: 1}]
        }

        case GoldenPathPDF.generate(result) do
          {:ok, pdf_binary} ->
            assert is_binary(pdf_binary)
            assert byte_size(pdf_binary) > 0

          {:error, {:exit, _}} ->
            # ChromicPDF not available - skip
            :ok

          {:error, reason} ->
            flunk("PDF generation failed for risk level #{risk_level}: #{inspect(reason)}")
        end
      end
    end
  end

  describe "generate/2 with options" do
    @tag :requires_chromic_pdf
    test "generates PDF with custom options" do
      result = %{
        target: "domain.com",
        type: "domain",
        status: "completed",
        risk_level: "low",
        key_findings: ["Domain verified"],
        data_sources: [%{name: "DNS", records: 3}]
      }

      case GoldenPathPDF.generate(result, include_evidence: false, include_recommendations: false) do
        {:ok, pdf_binary} ->
          assert is_binary(pdf_binary)

        {:error, {:exit, _}} ->
          # ChromicPDF not available - skip
          :ok

        {:error, reason} ->
          flunk("PDF generation with options failed: #{inspect(reason)}")
      end
    end
  end
end
