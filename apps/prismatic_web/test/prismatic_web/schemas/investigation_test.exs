defmodule PrismaticWeb.Schemas.InvestigationTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Schemas.Investigation

  describe "changeset/2" do
    @valid_attrs %{
      "investigation_id" => "test_inv_123",
      "target" => "test@example.com",
      "type" => "email",
      "status" => "active"
    }

    @invalid_attrs %{
      "target" => nil,
      "type" => nil,
      "status" => "invalid_status"
    }

    test "changeset with valid attributes" do
      changeset = Investigation.changeset(%Investigation{}, @valid_attrs)
      assert changeset.valid?
      assert get_change(changeset, :investigation_id) == "test_inv_123"
      assert get_change(changeset, :target) == "test@example.com"
      assert get_change(changeset, :type) == "email"
      assert get_change(changeset, :status) == "active"
    end

    test "changeset with invalid attributes" do
      changeset = Investigation.changeset(%Investigation{}, @invalid_attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).target
      assert "can't be blank" in errors_on(changeset).type
      assert "is invalid" in errors_on(changeset).status
    end

    test "validates required fields" do
      changeset = Investigation.changeset(%Investigation{}, %{})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).investigation_id
      assert "can't be blank" in errors_on(changeset).target
      assert "can't be blank" in errors_on(changeset).type
      assert "can't be blank" in errors_on(changeset).status
    end

    test "validates status inclusion" do
      invalid_status = %{@valid_attrs | "status" => "invalid"}
      changeset = Investigation.changeset(%Investigation{}, invalid_status)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).status
    end

    test "validates type inclusion" do
      invalid_type = %{@valid_attrs | "type" => "invalid"}
      changeset = Investigation.changeset(%Investigation{}, invalid_type)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).type
    end

    test "validates progress range" do
      invalid_progress = %{@valid_attrs | "progress" => 150}
      changeset = Investigation.changeset(%Investigation{}, invalid_progress)
      refute changeset.valid?
      assert "must be less than or equal to 100" in errors_on(changeset).progress
    end
  end

  describe "create_changeset/1" do
    test "creates changeset with defaults" do
      attrs = %{
        "target" => "test@example.com",
        "type" => "email",
        "status" => "active"
      }

      changeset = Investigation.create_changeset(attrs)
      assert changeset.valid?
      assert get_change(changeset, :created_by) == "system"
      assert get_change(changeset, :version) == 1
      assert is_binary(get_change(changeset, :investigation_id))
    end
  end

  describe "update_progress_changeset/3" do
    setup do
      investigation = %Investigation{
        investigation_id: "test_123",
        target: "test@example.com",
        type: "email",
        status: "active",
        progress: 0
      }
      {:ok, investigation: investigation}
    end

    test "updates progress and status to running", %{investigation: investigation} do
      changeset = Investigation.update_progress_changeset(investigation, 50, %{"modified_by" => "test_user"})

      assert changeset.valid?
      assert get_change(changeset, :progress) == 50
      assert get_change(changeset, :status) == "running"
      assert get_change(changeset, :modified_by) == "test_user"
    end

    test "sets status to completed when progress is 100", %{investigation: investigation} do
      changeset = Investigation.update_progress_changeset(investigation, 100, %{})

      assert changeset.valid?
      assert get_change(changeset, :progress) == 100
      assert get_change(changeset, :status) == "completed"
      assert get_change(changeset, :completed_at) != nil
    end
  end

  describe "complete_investigation_changeset/3" do
    setup do
      started_at = DateTime.add(DateTime.utc_now(), -300, :second)
      investigation = %Investigation{
        investigation_id: "test_123",
        target: "test@example.com",
        type: "email",
        status: "running",
        started_at: started_at
      }
      {:ok, investigation: investigation}
    end

    test "completes investigation with final data", %{investigation: investigation} do
      final_data = %{
        "results" => %{"findings" => ["test finding"]},
        "confidence_score" => 0.95
      }

      changeset = Investigation.complete_investigation_changeset(investigation, final_data, "test_user")

      assert changeset.valid?
      assert get_change(changeset, :status) == "completed"
      assert get_change(changeset, :progress) == 100
      assert get_change(changeset, :results) == final_data["results"]
      assert get_change(changeset, :confidence_score) == 0.95
      assert get_change(changeset, :modified_by) == "test_user"
      assert get_change(changeset, :completed_at) != nil
      assert get_change(changeset, :duration_seconds) > 0
    end
  end
end
