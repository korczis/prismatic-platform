defmodule PrismaticPerimeterWeb.Audit.ExporterPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.Audit.Exporter.

  Tests audit export and replay functionality.
  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Audit.Exporter

  # Generator helpers
  defp workspace_id_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 5, max_length: 20), fn id ->
      StreamData.constant("workspace-#{id}")
    end)
  end

  defp domain_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 1, max_length: 20), fn name ->
      StreamData.bind(StreamData.member_of(["com", "org", "net", "io"]), fn tld ->
        StreamData.constant("#{name}.#{tld}")
      end)
    end)
  end

  defp assessment_generator do
    StreamData.fixed_map(%{
      domain: domain_generator(),
      risk_score: StreamData.float(min: 0.0, max: 1.0),
      findings: StreamData.list_of(StreamData.string(:alphanumeric, min_length: 1))
    })
  end

  describe "export/2 with workspace_id" do
    @tag :property
    property "returns valid result for workspace_id" do
      check all workspace_id <- workspace_id_generator() do
        result = Exporter.export(workspace_id, [])

        case result do
          {:ok, export_data} ->
            assert is_map(export_data) or is_binary(export_data)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :no_data]
        end
      end
    end
  end

  describe "export/3 with domain and assessment" do
    @tag :property
    property "returns valid result for domain and assessment" do
      check all domain <- domain_generator(),
                assessment <- assessment_generator() do
        result = Exporter.export(domain, assessment, [])

        case result do
          {:ok, export_data} ->
            assert is_map(export_data)
            assert Map.has_key?(export_data, :snapshot_id) or Map.has_key?(export_data, :data)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :invalid_assessment]
        end
      end
    end
  end

  describe "export_json/1" do
    @tag :property
    property "returns JSON string or error for workspace_id" do
      check all workspace_id <- workspace_id_generator() do
        result = Exporter.export_json(workspace_id)

        case result do
          {:ok, json} ->
            assert is_binary(json)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :no_data]
        end
      end
    end
  end

  describe "export_csv/1" do
    @tag :property
    property "returns CSV string or error for workspace_id" do
      check all workspace_id <- workspace_id_generator() do
        result = Exporter.export_csv(workspace_id)

        case result do
          {:ok, csv} ->
            assert is_binary(csv)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :no_data]
        end
      end
    end
  end

  describe "verify_integrity/1" do
    @tag :property
    property "returns verification result for hash strings" do
      check all hash <- StreamData.string(:alphanumeric, min_length: 64, max_length: 64) do
        result = Exporter.verify_integrity(hash)

        case result do
          {:ok, verification} ->
            assert is_map(verification)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :not_found, :invalid_hash]
        end
      end
    end
  end

  describe "replay/1" do
    @tag :property
    property "returns replay result for snapshot_id" do
      check all snapshot_id <- StreamData.string(:alphanumeric, min_length: 10, max_length: 30) do
        result = Exporter.replay(snapshot_id)

        case result do
          {:ok, replay_result} ->
            assert is_map(replay_result)

          {:error, reason} ->
            assert reason in [:noproc, :timeout, :not_found, :invalid_snapshot]
        end
      end
    end
  end
end
