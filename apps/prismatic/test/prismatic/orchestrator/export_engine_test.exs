defmodule Prismatic.Orchestrator.ExportEngineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{Artifact, ExportEngine}

  setup do
    artifact =
      Artifact.new(
        "job-123",
        1,
        :ir_result,
        %{
          findings: ["threat detected", "suspicious activity"],
          confidence: 0.85,
          summary: "Security analysis complete"
        },
        %{processor: "IR.Engine", execution_time_ms: 1234}
      )

    artifact = %{artifact | tags: ["security", "urgent"]}

    {:ok, artifact: artifact}
  end

  describe "export/3 - JSON format" do
    test "exports artifact to JSON", %{artifact: artifact} do
      {:ok, json} = ExportEngine.export(artifact, :json)

      assert is_binary(json)
      decoded = Jason.decode!(json)

      assert decoded["id"] == artifact.id
      assert decoded["type"] == "ir_result"
      assert decoded["job_id"] == "job-123"
      assert decoded["data"]["confidence"] == 0.85
    end

    test "exports JSON without metadata when option set", %{artifact: artifact} do
      {:ok, json} = ExportEngine.export(artifact, :json, %{include_metadata: false})

      decoded = Jason.decode!(json)

      assert Map.has_key?(decoded, "id")
      assert Map.has_key?(decoded, "type")
      assert Map.has_key?(decoded, "data")
      refute Map.has_key?(decoded, "metadata")
    end

    test "exports compact JSON when pretty: false", %{artifact: artifact} do
      {:ok, compact} = ExportEngine.export(artifact, :json, %{pretty: false})

      refute String.contains?(compact, "\n  ")
    end
  end

  describe "export/3 - Markdown format" do
    test "exports artifact to Markdown", %{artifact: artifact} do
      {:ok, markdown} = ExportEngine.export(artifact, :markdown)

      assert is_binary(markdown)
      assert String.contains?(markdown, "# Artifact:")
      assert String.contains?(markdown, "**Type**: `ir_result`")
      assert String.contains?(markdown, "**Job ID**: `job-123`")
      assert String.contains?(markdown, "## Data")
      assert String.contains?(markdown, "security, urgent")
    end

    test "excludes metadata section when option set", %{artifact: artifact} do
      {:ok, markdown} = ExportEngine.export(artifact, :markdown, %{include_metadata: false})

      refute String.contains?(markdown, "## Metadata")
    end
  end

  describe "export/3 - HTML format" do
    test "exports artifact to HTML", %{artifact: artifact} do
      {:ok, html} = ExportEngine.export(artifact, :html)

      assert is_binary(html)
      assert String.contains?(html, "<!DOCTYPE html>")
      assert String.contains?(html, "<h1>Artifact #{artifact.id}</h1>")
      assert String.contains?(html, "<strong>Type:</strong> ir_result")
      assert String.contains?(html, "class=\"tag\">security</span>")
      assert String.contains?(html, "class=\"tag\">urgent</span>")
    end

    test "includes styling and proper structure", %{artifact: artifact} do
      {:ok, html} = ExportEngine.export(artifact, :html)

      assert String.contains?(html, "<style>")
      assert String.contains?(html, "font-family:")
      assert String.contains?(html, "<div class=\"container\">")
    end
  end

  describe "export/3 - CSV format" do
    test "exports artifact to CSV", %{artifact: artifact} do
      {:ok, csv} = ExportEngine.export(artifact, :csv)

      assert is_binary(csv)
      rows = String.split(csv, "\n")

      assert length(rows) == 2
      [headers, data] = rows

      assert String.contains?(headers, "id,job_id,seq,type")
      assert String.contains?(data, artifact.id)
      assert String.contains?(data, "job-123")
    end

    test "handles nested data in CSV", %{artifact: artifact} do
      {:ok, csv} = ExportEngine.export(artifact, :csv)

      assert String.contains?(csv, "data.")
    end
  end

  describe "export/3 - XML format" do
    test "exports artifact to XML", %{artifact: artifact} do
      {:ok, xml} = ExportEngine.export(artifact, :xml)

      assert is_binary(xml)
      assert String.starts_with?(xml, "<?xml version=\"1.0\"")
      assert String.contains?(xml, "<artifact>")
      assert String.contains?(xml, "<id>#{artifact.id}</id>")
      assert String.contains?(xml, "<type>ir_result</type>")
      assert String.contains?(xml, "<version>1.0.0</version>")
      assert String.contains?(xml, "</artifact>")
    end

    test "includes tags in XML export", %{artifact: artifact} do
      {:ok, xml} = ExportEngine.export(artifact, :xml)

      assert String.contains?(xml, "<tags>")
      assert String.contains?(xml, "<tag>security</tag>")
      assert String.contains?(xml, "<tag>urgent</tag>")
    end
  end

  describe "export/3 - PDF format" do
    test "returns not implemented error for PDF", %{artifact: artifact} do
      assert {:error, :pdf_export_not_implemented} = ExportEngine.export(artifact, :pdf)
    end
  end

  describe "export/3 - unsupported format" do
    test "returns error for unsupported format", %{artifact: artifact} do
      assert {:error, {:unsupported_format, :yaml}} = ExportEngine.export(artifact, :yaml)
    end
  end

  describe "export_batch/4" do
    test "exports multiple artifacts" do
      artifacts = [
        Artifact.new("job-1", 1, :ir_result, %{data: "test1"}, %{}),
        Artifact.new("job-1", 2, :ir_result, %{data: "test2"}, %{}),
        Artifact.new("job-1", 3, :ir_result, %{data: "test3"}, %{})
      ]

      {:ok, results} = ExportEngine.export_batch(artifacts, :json)

      assert length(results) == 3
      assert Enum.all?(results, &match?({:ok, _}, &1))
    end

    test "exports batch with file output" do
      artifacts = [
        Artifact.new("job-1", 1, :ir_result, %{data: "test"}, %{})
      ]

      output_dir = System.tmp_dir!()

      {:ok, results} = ExportEngine.export_batch(artifacts, :json, output_dir)

      assert length(results) == 1

      {:ok, result} = hd(results)
      assert File.exists?(result.path)
    end
  end
end
