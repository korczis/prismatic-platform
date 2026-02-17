defmodule PrismaticDd.PersistenceTest do
  use ExUnit.Case

  alias PrismaticDd.Persistence
  alias PrismaticOsintCore.Schemas.Finding

  setup do
    # Configure Ecto sandbox for test isolation
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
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
    test "persists a completed session with no findings" do
      session_state = %{@test_session_state | id: Ecto.UUID.generate()}

      assert {:ok, record} = Persistence.persist_session(session_state)
      assert record.id == session_state.id
      assert record.target_type == "company"
      assert record.target_query == "12345678"
      assert record.status == "completed"
    end

    test "persists a session with findings" do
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

    test "persisted session is retrievable" do
      session_id = Ecto.UUID.generate()
      session_state = %{@test_session_state | id: session_id}

      {:ok, _record} = Persistence.persist_session(session_state)

      assert {:ok, retrieved} = Persistence.get_investigation(session_id)
      assert retrieved.id == session_id
      assert retrieved.target_type == "company"
    end
  end

  describe "list_investigations/1" do
    test "returns list of investigations" do
      # Persist a test investigation
      session_id = Ecto.UUID.generate()
      session_state = %{@test_session_state | id: session_id}
      {:ok, _record} = Persistence.persist_session(session_state)

      investigations = Persistence.list_investigations()
      assert is_list(investigations)
      assert length(investigations) > 0
    end

    test "filters by status" do
      session_id = Ecto.UUID.generate()
      session_state = %{@test_session_state | id: session_id, status: :completed}
      {:ok, _record} = Persistence.persist_session(session_state)

      results = Persistence.list_investigations(status: :completed)
      assert Enum.all?(results, fn r -> r.status == "completed" end)
    end

    test "filters by target_type" do
      session_id = Ecto.UUID.generate()
      session_state = %{@test_session_state | id: session_id}
      {:ok, _record} = Persistence.persist_session(session_state)

      results = Persistence.list_investigations(target_type: :company)
      assert Enum.all?(results, fn r -> r.target_type == "company" end)
    end

    test "respects limit" do
      results = Persistence.list_investigations(limit: 2)
      assert length(results) <= 2
    end
  end

  describe "get_findings/2" do
    test "returns findings for an investigation" do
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

  describe "stats/0" do
    test "returns investigation statistics" do
      stats = Persistence.stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_investigations)
      assert Map.has_key?(stats, :by_status)
      assert Map.has_key?(stats, :by_type)
      assert Map.has_key?(stats, :total_findings)
    end
  end
end
