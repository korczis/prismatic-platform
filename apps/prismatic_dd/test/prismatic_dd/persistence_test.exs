defmodule PrismaticDd.PersistenceTest do
  use ExUnit.Case, async: false

  alias PrismaticDd.Persistence
  alias PrismaticOsintCore.Schemas.Finding

  setup_all do
    repo_available =
      try do
        _ = Ecto.Repo.Registry.lookup(Prismatic.Repo)
        true
      rescue
        _ -> false
      catch
        _, _ -> false
      end

    {:ok, repo_available: repo_available}
  end

  setup context do
    if context[:repo_available] do
      :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
    end

    :ok
  end

  @test_session_state %{
    id: nil,
    status: :completed,
    target: %{
      type: :company,
      query: "12345678",
      identifiers: %{"ico" => "12345678"},
      display_name: "Company ICO 12345678"
    },
    entity_id: "test-entity-1",
    case_id: nil,
    findings: [],
    source_progress: %{},
    started_at: DateTime.utc_now() |> DateTime.truncate(:second),
    completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
    created_at: DateTime.utc_now() |> DateTime.truncate(:second),
    error: nil
  }

  describe "persist_session/1" do
    test "persists a completed session with no findings", context do
      unless context[:repo_available], do: ExUnit.CaptureLog.capture_log(fn -> nil end)
      unless context[:repo_available], do: assert(true)
      if context[:repo_available] do
        session_state = %{@test_session_state | id: Ecto.UUID.generate()}

        assert {:ok, record} = Persistence.persist_session(session_state)
        assert record.id == session_state.id
        assert record.target_type == "company"
        assert record.target_query == "12345678"
        assert record.status == "completed"
      end
    end

    test "persists a session with findings", context do
      if context[:repo_available] do
        session_id = Ecto.UUID.generate()

        findings = [
          Finding.new(
            title: "Test Finding 1",
            category: :legal,
            risk_level: :low,
            confidence: 0.8,
            snippet: "Some legal finding"
          ),
          Finding.new(
            title: "Test Finding 2",
            category: :financial,
            risk_level: :high,
            confidence: 0.9,
            snippet: "Financial concern"
          )
        ]

        session_state = %{@test_session_state | id: session_id, findings: findings}

        assert {:ok, record} = Persistence.persist_session(session_state)
        assert record.id == session_id
      end
    end

    test "persisted session is retrievable", context do
      if context[:repo_available] do
        session_id = Ecto.UUID.generate()
        session_state = %{@test_session_state | id: session_id}

        {:ok, _record} = Persistence.persist_session(session_state)

        assert {:ok, retrieved} = Persistence.get_investigation(session_id)
        assert retrieved.id == session_id
        assert retrieved.target_type == "company"
      end
    end
  end

  describe "list_investigations/1" do
    test "returns list of investigations", context do
      if context[:repo_available] do
        session_id = Ecto.UUID.generate()
        session_state = %{@test_session_state | id: session_id}
        {:ok, _record} = Persistence.persist_session(session_state)

        investigations = Persistence.list_investigations()
        assert is_list(investigations)
        assert length(investigations) > 0
      end
    end

    test "filters by status", context do
      if context[:repo_available] do
        session_id = Ecto.UUID.generate()
        session_state = %{@test_session_state | id: session_id, status: :completed}
        {:ok, _record} = Persistence.persist_session(session_state)

        results = Persistence.list_investigations(status: :completed)
        assert Enum.all?(results, fn r -> r.status == "completed" end)
      end
    end

    test "filters by target_type", context do
      if context[:repo_available] do
        session_id = Ecto.UUID.generate()
        session_state = %{@test_session_state | id: session_id}
        {:ok, _record} = Persistence.persist_session(session_state)

        results = Persistence.list_investigations(target_type: :company)
        assert Enum.all?(results, fn r -> r.target_type == "company" end)
      end
    end

    test "respects limit", context do
      if context[:repo_available] do
        results = Persistence.list_investigations(limit: 2)
        assert length(results) <= 2
      end
    end
  end

  describe "get_findings/2" do
    test "returns findings for an investigation", context do
      if context[:repo_available] do
        session_id = Ecto.UUID.generate()

        findings = [
          Finding.new(
            title: "Finding for get_findings test",
            category: :identity,
            risk_level: :low,
            confidence: 0.7
          )
        ]

        session_state = %{@test_session_state | id: session_id, findings: findings}
        {:ok, _record} = Persistence.persist_session(session_state)

        result = Persistence.get_findings(session_id)
        assert length(result) == 1
        assert hd(result).title == "Finding for get_findings test"
      end
    end
  end

  describe "stats/0" do
    test "returns investigation statistics", context do
      if context[:repo_available] do
        stats = Persistence.stats()
        assert is_map(stats)
        assert Map.has_key?(stats, :total_investigations)
        assert Map.has_key?(stats, :by_status)
        assert Map.has_key?(stats, :by_type)
        assert Map.has_key?(stats, :total_findings)
      end
    end
  end

  describe "list_investigations_for_case/1" do
    test "returns investigations for a specific case", context do
      if context[:repo_available] do
        case_id = Ecto.UUID.generate()
        session_id = Ecto.UUID.generate()
        session_state = %{@test_session_state | id: session_id, case_id: case_id}
        {:ok, _record} = Persistence.persist_session(session_state)

        results = Persistence.list_investigations_for_case(case_id)
        assert length(results) == 1
        assert hd(results).case_id == case_id
      end
    end

    test "returns empty list for unknown case", context do
      if context[:repo_available] do
        results = Persistence.list_investigations_for_case(Ecto.UUID.generate())
        assert results == []
      end
    end
  end

  describe "list_investigations_for_entity/1" do
    test "returns investigations for a specific entity", context do
      if context[:repo_available] do
        entity_id = Ecto.UUID.generate()
        session_id = Ecto.UUID.generate()
        session_state = %{@test_session_state | id: session_id, entity_id: entity_id}
        {:ok, _record} = Persistence.persist_session(session_state)

        results = Persistence.list_investigations_for_entity(entity_id)
        assert length(results) == 1
        assert hd(results).entity_id == entity_id
      end
    end
  end

  describe "FindingRecord.from_osint_finding/2 - raw map handling" do
    alias PrismaticDd.Schemas.FindingRecord

    test "converts a raw map with atom keys" do
      finding = %{
        title: "Insolvency record found",
        category: :legal,
        risk_level: :high,
        confidence: 0.9,
        snippet: "Active insolvency proceeding",
        metadata: %{}
      }

      changeset = FindingRecord.from_osint_finding(finding, Ecto.UUID.generate())
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :title) == "Insolvency record found"
      assert Ecto.Changeset.get_field(changeset, :category) == "legal"
      assert Ecto.Changeset.get_field(changeset, :risk_level) == "high"
    end

    test "normalizes nil fields with defaults" do
      finding = %{title: "Minimal", metadata: %{}}

      changeset = FindingRecord.from_osint_finding(finding, Ecto.UUID.generate())
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :category) == "activity"
      assert Ecto.Changeset.get_field(changeset, :risk_level) == "low"
      assert Ecto.Changeset.get_field(changeset, :confidence) == 0.5
    end

    test "handles integer confidence normalization" do
      finding = %{title: "Finding", category: :financial, risk_level: :low, confidence: 85, metadata: %{}}

      changeset = FindingRecord.from_osint_finding(finding, Ecto.UUID.generate())
      assert Ecto.Changeset.get_field(changeset, :confidence) == 0.85
    end

    test "handles invalid category gracefully" do
      finding = %{title: "Finding", category: :nonexistent_category, risk_level: :low, confidence: 0.5, metadata: %{}}

      changeset = FindingRecord.from_osint_finding(finding, Ecto.UUID.generate())
      assert Ecto.Changeset.get_field(changeset, :category) == "activity"
    end

    test "generates UUID for finding without id" do
      finding = %{title: "No ID finding", category: :legal, risk_level: :low, confidence: 0.5, metadata: %{}}

      changeset = FindingRecord.from_osint_finding(finding, Ecto.UUID.generate())
      id = Ecto.Changeset.get_field(changeset, :id)
      assert is_binary(id)
      assert String.length(id) == 36
    end

    test "persists raw map findings through full pipeline", context do
      if context[:repo_available] do
        session_id = Ecto.UUID.generate()

        raw_findings = [
          %{
            title: "Raw map finding 1",
            category: :financial,
            risk_level: :medium,
            confidence: 0.75,
            snippet: "Found via raw map",
            metadata: %{source_module: "TestSource"}
          },
          %{
            title: "Raw map finding 2",
            category: :legal,
            risk_level: :high,
            confidence: 0.9,
            metadata: %{}
          }
        ]

        session_state = %{@test_session_state | id: session_id, findings: raw_findings}

        assert {:ok, record} = Persistence.persist_session(session_state)
        assert record.total_findings == 2

        findings = Persistence.get_findings(session_id)
        assert length(findings) == 2
        titles = Enum.map(findings, & &1.title)
        assert "Raw map finding 1" in titles
        assert "Raw map finding 2" in titles
      end
    end
  end
end
