defmodule PrismaticDd.Schemas.InvestigationRecordTest do
  use ExUnit.Case

  alias PrismaticDd.Schemas.InvestigationRecord

  @valid_attrs %{
    id: Ecto.UUID.generate(),
    target_type: "company",
    target_query: "12345678",
    target_display_name: "Test Company",
    status: "created",
    entity_id: "entity-001",
    case_id: "case-001",
    sources_queried: 5,
    successful_sources: ["ARES", "Justice"],
    failed_sources: ["ISIR"],
    total_findings: 3,
    duration_ms: 1500,
    metadata: %{"batch" => "test"},
    started_at: DateTime.utc_now() |> DateTime.truncate(:second),
    completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
  }

  describe "changeset/2" do
    test "valid changeset with all fields" do
      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, @valid_attrs)
      assert changeset.valid?
    end

    test "valid changeset with only required fields" do
      attrs = %{
        id: Ecto.UUID.generate(),
        target_type: "person",
        target_query: "John Doe",
        target_display_name: "John Doe",
        status: "created"
      }

      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      assert changeset.valid?
    end

    test "invalid without id" do
      attrs = Map.delete(@valid_attrs, :id)
      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).id
    end

    test "invalid without target_type" do
      attrs = Map.delete(@valid_attrs, :target_type)
      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).target_type
    end

    test "invalid without target_query" do
      attrs = Map.delete(@valid_attrs, :target_query)
      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).target_query
    end

    test "invalid without target_display_name" do
      attrs = Map.delete(@valid_attrs, :target_display_name)
      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).target_display_name
    end

    test "status defaults to created when not provided" do
      # status has default: "created" in schema, so validate_required passes
      attrs = Map.delete(@valid_attrs, :status)
      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :status) == "created"
    end

    test "valid with all status values" do
      for status <- ~w(created running completed failed) do
        attrs = Map.put(@valid_attrs, :status, status)
        changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
        assert changeset.valid?, "Expected valid for status: #{status}"
      end
    end

    test "invalid with invalid status" do
      attrs = Map.put(@valid_attrs, :status, "invalid_status")
      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      refute changeset.valid?
    end

    test "valid with all target types" do
      for type <- ~w(company person domain ip email query) do
        attrs = Map.put(@valid_attrs, :target_type, type)
        changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
        assert changeset.valid?, "Expected valid for target_type: #{type}"
      end
    end

    test "invalid with invalid target_type" do
      attrs = Map.put(@valid_attrs, :target_type, "invalid_type")
      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      refute changeset.valid?
    end

    test "defaults sources_queried to 0" do
      attrs = %{
        id: Ecto.UUID.generate(),
        target_type: "company",
        target_query: "test",
        target_display_name: "Test",
        status: "created"
      }

      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :sources_queried) == 0
    end

    test "defaults successful_sources to empty list" do
      attrs = %{
        id: Ecto.UUID.generate(),
        target_type: "company",
        target_query: "test",
        target_display_name: "Test",
        status: "created"
      }

      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :successful_sources) == []
    end

    test "defaults failed_sources to empty list" do
      attrs = %{
        id: Ecto.UUID.generate(),
        target_type: "company",
        target_query: "test",
        target_display_name: "Test",
        status: "created"
      }

      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :failed_sources) == []
    end

    test "defaults total_findings to 0" do
      attrs = %{
        id: Ecto.UUID.generate(),
        target_type: "company",
        target_query: "test",
        target_display_name: "Test",
        status: "created"
      }

      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :total_findings) == 0
    end

    test "defaults metadata to empty map" do
      attrs = %{
        id: Ecto.UUID.generate(),
        target_type: "company",
        target_query: "test",
        target_display_name: "Test",
        status: "created"
      }

      changeset = InvestigationRecord.changeset(%InvestigationRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end
  end

  describe "from_session_state/1" do
    test "creates changeset from session state" do
      session_id = Ecto.UUID.generate()

      session_state = %{
        id: session_id,
        status: :completed,
        target: %{
          type: :company,
          query: "12345678",
          identifiers: %{"ico" => "12345678"},
          display_name: "Test Corp"
        },
        entity_id: "entity-1",
        case_id: "case-1",
        findings: [%{title: "Finding 1"}, %{title: "Finding 2"}],
        source_progress: %{
          ModuleA => :done,
          ModuleB => :done,
          ModuleC => {:error, "timeout"}
        },
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      changeset = InvestigationRecord.from_session_state(session_state)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :id) == session_id
      assert Ecto.Changeset.get_field(changeset, :target_type) == "company"
      assert Ecto.Changeset.get_field(changeset, :target_query) == "12345678"
      assert Ecto.Changeset.get_field(changeset, :target_display_name) == "Test Corp"
      assert Ecto.Changeset.get_field(changeset, :status) == "completed"
      assert Ecto.Changeset.get_field(changeset, :entity_id) == "entity-1"
      assert Ecto.Changeset.get_field(changeset, :case_id) == "case-1"
      assert Ecto.Changeset.get_field(changeset, :sources_queried) == 3
      assert Ecto.Changeset.get_field(changeset, :total_findings) == 2
    end

    test "extracts successful source names" do
      session_state = %{
        id: Ecto.UUID.generate(),
        status: :completed,
        target: %{
          type: :person,
          query: "John Doe",
          identifiers: %{},
          display_name: "John Doe"
        },
        entity_id: nil,
        case_id: nil,
        findings: [],
        source_progress: %{
          SomeModule => :done,
          AnotherModule => :done,
          FailedModule => {:error, "timeout"}
        },
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      changeset = InvestigationRecord.from_session_state(session_state)
      successful = Ecto.Changeset.get_field(changeset, :successful_sources)
      assert length(successful) == 2
    end

    test "extracts failed source names" do
      session_state = %{
        id: Ecto.UUID.generate(),
        status: :failed,
        target: %{
          type: :domain,
          query: "example.com",
          identifiers: %{},
          display_name: "example.com"
        },
        entity_id: nil,
        case_id: nil,
        findings: [],
        source_progress: %{
          WorkingModule => :done,
          BrokenModule => {:error, "connection refused"},
          TimeoutModule => {:error, "timeout"}
        },
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      changeset = InvestigationRecord.from_session_state(session_state)
      failed = Ecto.Changeset.get_field(changeset, :failed_sources)
      assert length(failed) == 2
    end

    test "handles empty source progress" do
      session_state = %{
        id: Ecto.UUID.generate(),
        status: :created,
        target: %{
          type: :email,
          query: "test@example.com",
          identifiers: %{},
          display_name: "test@example.com"
        },
        entity_id: nil,
        case_id: nil,
        findings: [],
        source_progress: %{},
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        completed_at: nil
      }

      changeset = InvestigationRecord.from_session_state(session_state)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :sources_queried) == 0
      assert Ecto.Changeset.get_field(changeset, :successful_sources) == []
      assert Ecto.Changeset.get_field(changeset, :failed_sources) == []
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
