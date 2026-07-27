defmodule PrismaticDd.ProvenanceEmissionTest do
  # async: false - mutates the :prismatic_osint_core, :repo application env.
  use ExUnit.Case, async: false

  alias PrismaticDd.ProvenanceEmission
  alias PrismaticDd.Schemas.FetchRecord

  @content_hash String.duplicate("ab", 32)

  defp fetch_record(overrides \\ %{}) do
    struct!(
      FetchRecord,
      Map.merge(
        %{
          id: Ecto.UUID.generate(),
          source_group: "forbes",
          source_adapter: "PrismaticOsintSources.Adapters.Czech.ForbesCz",
          source_id: "1",
          raw_data: %{"name" => "Test Person", "rank" => 1},
          content_hash: @content_hash,
          fetch_version: 1,
          fetched_at: DateTime.utc_now(),
          status: "pending"
        },
        overrides
      )
    )
  end

  defp entity_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        type: "person",
        name: "Test Person",
        source_group: "forbes",
        source_id: "1",
        identifiers: %{},
        attributes: %{"rank" => 1, "net_worth_czk" => 1_000_000}
      },
      overrides
    )
  end

  describe "build_assertion_attrs/2 (pure)" do
    test "builds a contract-conformant assertion from a fetch record + normalize output" do
      assert {:ok, attrs} = ProvenanceEmission.build_assertion_attrs(fetch_record(), entity_attrs())

      assert attrs.artifact_hash == @content_hash
      assert attrs.subject_entity_ref == "forbes:1"
      assert attrs.predicate == "dd.entity_normalized"
      assert attrs.confidence == 0.9
      assert attrs.extractor == "PrismaticDd.ProvenanceEmission/1.0.0"
      assert %DateTime{} = attrs.extracted_at

      assert attrs.object["name"] == "Test Person"
      assert attrs.object["type"] == "person"
      assert attrs.object["source_group"] == "forbes"
      assert attrs.object["attributes"] == %{"rank" => 1, "net_worth_czk" => 1_000_000}
    end

    test "falls back to the entity name when source_id is missing" do
      attrs_input = entity_attrs() |> Map.delete(:source_id)

      assert {:ok, attrs} = ProvenanceEmission.build_assertion_attrs(fetch_record(), attrs_input)
      assert attrs.subject_entity_ref == "forbes:Test Person"
    end

    test "rejects fetch records without a valid 64-hex content hash" do
      for bad_hash <- [nil, "short", String.upcase(@content_hash)] do
        record = fetch_record(%{content_hash: bad_hash})

        assert {:error, :invalid_artifact_hash} =
                 ProvenanceEmission.build_assertion_attrs(record, entity_attrs())
      end
    end

    test "rejects normalize output without any subject reference" do
      attrs_input = entity_attrs() |> Map.delete(:source_id) |> Map.delete(:name)

      assert {:error, :invalid_entity_attrs} =
               ProvenanceEmission.build_assertion_attrs(fetch_record(), attrs_input)
    end
  end

  describe "emit_from_fetch_record/2 (best-effort-explicit)" do
    setup do
      original_repo = Application.get_env(:prismatic_osint_core, :repo)
      Application.put_env(:prismatic_osint_core, :repo, nil)

      on_exit(fn ->
        Application.put_env(:prismatic_osint_core, :repo, original_repo)
      end)

      :ok
    end

    defp attach_telemetry(event) do
      handler_id = "dd-provenance-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler_id,
          event,
          fn ev, measurements, metadata, test_pid ->
            send(test_pid, {:telemetry, ev, measurements, metadata})
          end,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler_id) end)
    end

    test "repo unavailable: failure telemetry + error tuple, no crash" do
      attach_telemetry([:prismatic_dd, :provenance, :assertion_emission_failed])

      record = fetch_record()

      assert {:error, :repo_unavailable} =
               ProvenanceEmission.emit_from_fetch_record(record, entity_attrs())

      record_id = record.id

      assert_receive {:telemetry, [:prismatic_dd, :provenance, :assertion_emission_failed],
                      %{count: 1},
                      %{
                        fetch_record_id: ^record_id,
                        artifact_hash: @content_hash,
                        reason: :repo_unavailable
                      }}
    end

    test "invalid fetch record hash: failure telemetry + error tuple before any repo call" do
      attach_telemetry([:prismatic_dd, :provenance, :assertion_emission_failed])

      record = fetch_record(%{content_hash: "not-a-hash"})

      assert {:error, :invalid_artifact_hash} =
               ProvenanceEmission.emit_from_fetch_record(record, entity_attrs())

      assert_receive {:telemetry, [:prismatic_dd, :provenance, :assertion_emission_failed],
                      %{count: 1}, %{reason: :invalid_artifact_hash}}
    end
  end
end
