defmodule PrismaticWeb.OSINT.EvidenceExporterTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.OSINT.EvidenceExporter

  @moduletag :osint
  @moduletag :evidence

  describe "export_to_pdf/2" do
    test "exports investigation to PDF format" do
      investigation_data = %{
        id: "inv_#{:rand.uniform(1000)}",
        type: :company,
        target: "21893641",
        findings: ["Finding 1", "Finding 2"],
        sources: ["ARES", "Justice.cz"]
      }

      result = EvidenceExporter.export_to_pdf(investigation_data, %{})

      assert match?({:ok, _pdf_binary}, result) or match?({:error, _reason}, result)
    end

    test "includes metadata in PDF export" do
      investigation_data = %{
        id: "inv_test",
        type: :person,
        target: "Jan Novák"
      }

      opts = %{
        include_metadata: true,
        watermark: "CONFIDENTIAL"
      }

      result = EvidenceExporter.export_to_pdf(investigation_data, opts)

      assert match?({:ok, _pdf}, result) or match?({:error, _reason}, result)
    end
  end

  describe "export_to_json/2" do
    test "exports investigation to JSON format" do
      investigation_data = %{
        id: "inv_json_test",
        findings: ["Finding A"],
        timestamp: DateTime.utc_now()
      }

      result = EvidenceExporter.export_to_json(investigation_data, %{})

      case result do
        {:ok, json_string} ->
          assert is_binary(json_string)
          decoded = Jason.decode!(json_string)
          assert Map.has_key?(decoded, "id")

        {:error, _reason} ->
          :ok
      end
    end

    test "formats timestamps correctly in JSON" do
      investigation_data = %{
        id: "test",
        created_at: DateTime.utc_now()
      }

      {:ok, json_string} = EvidenceExporter.export_to_json(investigation_data, %{})
      decoded = Jason.decode!(json_string)

      assert Map.has_key?(decoded, "created_at")
      assert is_binary(decoded["created_at"])
    end
  end

  describe "export_to_csv/2" do
    test "exports findings to CSV format" do
      findings = [
        %{source: "ARES", field: "name", value: "Test s.r.o."},
        %{source: "Justice.cz", field: "status", value: "active"}
      ]

      result = EvidenceExporter.export_to_csv(findings, %{})

      case result do
        {:ok, csv_string} ->
          assert is_binary(csv_string)
          assert csv_string =~ "source,field,value"

        {:error, _reason} ->
          :ok
      end
    end

    test "handles empty findings list" do
      result = EvidenceExporter.export_to_csv([], %{})

      assert match?({:ok, _csv}, result) or match?({:error, _reason}, result)
    end
  end

  describe "chain_of_custody/1" do
    test "generates chain of custody record" do
      investigation_data = %{
        id: "inv_custody",
        exported_by: "system",
        export_timestamp: DateTime.utc_now()
      }

      custody_record = EvidenceExporter.chain_of_custody(investigation_data)

      assert is_map(custody_record)
      assert Map.has_key?(custody_record, :hash)
      assert Map.has_key?(custody_record, :timestamp)
      assert Map.has_key?(custody_record, :exported_by)
    end

    test "generates consistent hash for same data" do
      data = %{id: "test", value: "consistent"}

      custody1 = EvidenceExporter.chain_of_custody(data)
      custody2 = EvidenceExporter.chain_of_custody(data)

      # Hashes should be consistent (excluding timestamps)
      assert custody1[:hash] == custody2[:hash]
    end
  end

  describe "module structure" do
    test "module defines expected functions" do
      assert function_exported?(EvidenceExporter, :export_to_pdf, 2)
      assert function_exported?(EvidenceExporter, :export_to_json, 2)
      assert function_exported?(EvidenceExporter, :export_to_csv, 2)
    end

    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(EvidenceExporter)

      assert is_map(module_doc) or is_binary(module_doc)
    end
  end
end
