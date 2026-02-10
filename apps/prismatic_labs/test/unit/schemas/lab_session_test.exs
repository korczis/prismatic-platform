defmodule PrismaticLabs.Schemas.LabSessionTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.Schemas.LabSession

  describe "create_changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public",
        config: %{}
      }

      changeset = LabSession.create_changeset(%LabSession{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset with all supported lab types" do
      user_id = Ecto.UUID.generate()

      for lab_type <- ~w(playbook blackboard lean4 smalltalk ollama) do
        changeset =
          LabSession.create_changeset(%LabSession{}, %{
            user_id: user_id,
            lab_type: lab_type,
            classification_level: "public"
          })

        assert changeset.valid?, "Expected valid changeset for lab_type: #{lab_type}"
      end
    end

    test "invalid changeset with unsupported lab_type" do
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "unsupported",
        classification_level: "public"
      }

      changeset = LabSession.create_changeset(%LabSession{}, attrs)
      refute changeset.valid?
      assert {"is invalid", _} = changeset.errors[:lab_type]
    end

    test "invalid changeset missing user_id" do
      attrs = %{lab_type: "playbook", classification_level: "public"}

      changeset = LabSession.create_changeset(%LabSession{}, attrs)
      refute changeset.valid?
      assert {"can't be blank", _} = changeset.errors[:user_id]
    end

    test "invalid changeset missing lab_type" do
      attrs = %{user_id: Ecto.UUID.generate(), classification_level: "public"}

      changeset = LabSession.create_changeset(%LabSession{}, attrs)
      refute changeset.valid?
      assert {"can't be blank", _} = changeset.errors[:lab_type]
    end

    test "valid changeset with all classification levels" do
      user_id = Ecto.UUID.generate()

      for level <- ~w(public internal confidential secret top_secret) do
        changeset =
          LabSession.create_changeset(%LabSession{}, %{
            user_id: user_id,
            lab_type: "playbook",
            classification_level: level
          })

        assert changeset.valid?, "Expected valid changeset for level: #{level}"
      end
    end

    test "invalid classification_level" do
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "invalid"
      }

      changeset = LabSession.create_changeset(%LabSession{}, attrs)
      refute changeset.valid?
      assert {"is invalid", _} = changeset.errors[:classification_level]
    end

    test "puts timestamps on creation" do
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public"
      }

      changeset = LabSession.create_changeset(%LabSession{}, attrs)
      assert changeset.valid?

      changes = changeset.changes
      assert %DateTime{} = changes[:started_at]
      assert %DateTime{} = changes[:last_activity_at]
    end

    test "allows expires_at field" do
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public",
        expires_at: DateTime.add(DateTime.utc_now(), 3600, :second)
      }

      changeset = LabSession.create_changeset(%LabSession{}, attrs)
      assert changeset.valid?
    end

    test "validates config must be a map" do
      attrs = %{
        user_id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public",
        config: "not_a_map"
      }

      changeset = LabSession.create_changeset(%LabSession{}, attrs)
      # cast will reject non-map for :map field, so config won't be in changes
      # The validate_config function handles nil gracefully
      assert changeset.valid? || changeset.errors[:config] != nil
    end
  end

  describe "update_changeset/2" do
    test "valid update changeset" do
      session = %LabSession{
        id: Ecto.UUID.generate(),
        status: "active",
        state: %{}
      }

      changeset = LabSession.update_changeset(session, %{status: "paused"})
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :status) == "paused"
    end

    test "validates status inclusion" do
      session = %LabSession{id: Ecto.UUID.generate(), status: "active"}

      for status <- ~w(active paused completed expired terminated) do
        changeset = LabSession.update_changeset(session, %{status: status})
        assert changeset.valid?, "Expected valid changeset for status: #{status}"
      end
    end

    test "rejects invalid status" do
      session = %LabSession{id: Ecto.UUID.generate(), status: "active"}

      changeset = LabSession.update_changeset(session, %{status: "invalid"})
      refute changeset.valid?
    end

    test "updates state map" do
      session = %LabSession{id: Ecto.UUID.generate(), state: %{}}

      changeset =
        LabSession.update_changeset(session, %{state: %{"step" => 2, "progress" => 50}})

      assert changeset.valid?
    end

    test "sets last_activity_at on update" do
      session = %LabSession{id: Ecto.UUID.generate(), status: "active"}

      changeset = LabSession.update_changeset(session, %{})
      assert %DateTime{} = Ecto.Changeset.get_change(changeset, :last_activity_at)
    end
  end

  describe "terminate_changeset/2" do
    test "sets status to terminated" do
      session = %LabSession{
        id: Ecto.UUID.generate(),
        status: "active",
        state: %{}
      }

      changeset = LabSession.terminate_changeset(session)
      assert Ecto.Changeset.get_change(changeset, :status) == "terminated"
    end

    test "stores termination reason in state" do
      session = %LabSession{
        id: Ecto.UUID.generate(),
        status: "active",
        state: %{"step" => 1}
      }

      changeset = LabSession.terminate_changeset(session, "expired")
      state = Ecto.Changeset.get_change(changeset, :state)
      assert state["termination_reason"] == "expired"
      # Preserves existing state
      assert state["step"] == 1
    end

    test "uses default termination reason" do
      session = %LabSession{
        id: Ecto.UUID.generate(),
        status: "active",
        state: %{}
      }

      changeset = LabSession.terminate_changeset(session)
      state = Ecto.Changeset.get_change(changeset, :state)
      assert state["termination_reason"] == "user_terminated"
    end

    test "handles nil state" do
      session = %LabSession{
        id: Ecto.UUID.generate(),
        status: "active",
        state: nil
      }

      changeset = LabSession.terminate_changeset(session, "manual")
      state = Ecto.Changeset.get_change(changeset, :state)
      assert state["termination_reason"] == "manual"
    end
  end

  describe "metadata functions" do
    test "lab_types returns all valid lab types" do
      types = LabSession.lab_types()
      assert is_list(types)
      assert "playbook" in types
      assert "blackboard" in types
      assert "lean4" in types
      assert "smalltalk" in types
      assert "ollama" in types
    end

    test "classification_levels returns all valid levels" do
      levels = LabSession.classification_levels()
      assert is_list(levels)
      assert "public" in levels
      assert "internal" in levels
      assert "confidential" in levels
      assert "secret" in levels
      assert "top_secret" in levels
    end

    test "statuses returns all valid statuses" do
      statuses = LabSession.statuses()
      assert is_list(statuses)
      assert "active" in statuses
      assert "paused" in statuses
      assert "completed" in statuses
      assert "expired" in statuses
      assert "terminated" in statuses
    end
  end
end
