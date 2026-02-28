defmodule PrismaticLabs.Schemas.LabAuditTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.Schemas.LabAudit

  describe "create_changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "action" => "session_created",
        "metadata" => %{"lab_type" => "playbook"}
      }

      changeset = LabAudit.create_changeset(%LabAudit{}, attrs)
      assert changeset.valid?
    end

    test "requires user_id" do
      changeset = LabAudit.create_changeset(%LabAudit{}, %{"action" => "session_created"})
      refute changeset.valid?
      assert {"can't be blank", _} = changeset.errors[:user_id]
    end

    test "requires action" do
      changeset = LabAudit.create_changeset(%LabAudit{}, %{"user_id" => Ecto.UUID.generate()})
      refute changeset.valid?
    end

    test "validates classification_level inclusion" do
      for level <- ~w(public internal confidential secret top_secret) do
        changeset =
          LabAudit.create_changeset(%LabAudit{}, %{
            "user_id" => Ecto.UUID.generate(),
            "action" => "session_created",
            "classification_level" => level
          })

        assert changeset.valid?, "Expected valid changeset for level: #{level}"
      end
    end

    test "rejects invalid classification_level" do
      changeset =
        LabAudit.create_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "action" => "session_created",
          "classification_level" => "invalid"
        })

      refute changeset.valid?
    end

    test "sets inserted_at timestamp" do
      changeset =
        LabAudit.create_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "action" => "session_created"
        })

      assert %DateTime{} = Ecto.Changeset.get_change(changeset, :inserted_at)
    end

    test "accepts optional fields" do
      changeset =
        LabAudit.create_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "session_id" => Ecto.UUID.generate(),
          "action" => "session_created",
          "resource_type" => "session",
          "resource_id" => Ecto.UUID.generate(),
          "ip_address" => "192.168.1.1",
          "user_agent" => "TestAgent/1.0",
          "classification_level" => "internal"
        })

      assert changeset.valid?
    end
  end

  describe "security_changeset/2" do
    test "valid security changeset" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "action" => "unauthorized_access",
        "ip_address" => "192.168.1.100",
        "user_agent" => "Mozilla/5.0"
      }

      changeset = LabAudit.security_changeset(%LabAudit{}, attrs)
      assert changeset.valid?
    end

    test "requires ip_address for security changeset" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "action" => "unauthorized_access",
        "user_agent" => "Mozilla/5.0"
      }

      changeset = LabAudit.security_changeset(%LabAudit{}, attrs)
      refute changeset.valid?
    end

    test "requires user_agent for security changeset" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "action" => "unauthorized_access",
        "ip_address" => "192.168.1.100"
      }

      changeset = LabAudit.security_changeset(%LabAudit{}, attrs)
      refute changeset.valid?
    end

    test "validates security action types" do
      for action <- ~w(unauthorized_access security_violation permission_denied quota_exceeded) do
        changeset =
          LabAudit.security_changeset(%LabAudit{}, %{
            "user_id" => Ecto.UUID.generate(),
            "action" => action,
            "ip_address" => "127.0.0.1",
            "user_agent" => "Test/1.0"
          })

        assert changeset.valid?, "Expected valid changeset for action: #{action}"
      end
    end

    test "rejects non-security action" do
      changeset =
        LabAudit.security_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "action" => "session_created",
          "ip_address" => "127.0.0.1",
          "user_agent" => "Test/1.0"
        })

      refute changeset.valid?
    end
  end

  describe "session_changeset/2" do
    test "valid session changeset" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "session_id" => Ecto.UUID.generate(),
        "action" => "session_created"
      }

      changeset = LabAudit.session_changeset(%LabAudit{}, attrs)
      assert changeset.valid?
    end

    test "requires session_id" do
      changeset =
        LabAudit.session_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "action" => "session_created"
        })

      refute changeset.valid?
    end

    test "validates session action types" do
      session_id = Ecto.UUID.generate()
      user_id = Ecto.UUID.generate()

      for action <-
            ~w(session_created session_terminated session_paused session_resumed execution_started execution_completed execution_failed execution_timeout) do
        changeset =
          LabAudit.session_changeset(%LabAudit{}, %{
            "user_id" => user_id,
            "session_id" => session_id,
            "action" => action
          })

        assert changeset.valid?, "Expected valid changeset for action: #{action}"
      end
    end

    test "rejects non-session action" do
      changeset =
        LabAudit.session_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "session_id" => Ecto.UUID.generate(),
          "action" => "user_login"
        })

      refute changeset.valid?
    end
  end

  describe "execution_changeset/2" do
    test "valid execution changeset" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "session_id" => Ecto.UUID.generate(),
        "action" => "execution_started",
        "metadata" => %{
          "execution_type" => "lean4_check",
          "execution_id" => Ecto.UUID.generate()
        }
      }

      changeset = LabAudit.execution_changeset(%LabAudit{}, attrs)
      assert changeset.valid?
    end

    test "sets resource_type to execution" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "session_id" => Ecto.UUID.generate(),
        "action" => "execution_completed",
        "metadata" => %{
          "execution_id" => Ecto.UUID.generate(),
          "execution_time_ms" => 150
        }
      }

      changeset = LabAudit.execution_changeset(%LabAudit{}, attrs)
      assert Ecto.Changeset.get_change(changeset, :resource_type) == "execution"
    end

    test "validates execution_started metadata" do
      changeset =
        LabAudit.execution_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "session_id" => Ecto.UUID.generate(),
          "action" => "execution_started",
          "metadata" => %{}
        })

      refute changeset.valid?
    end

    test "validates execution_completed metadata" do
      changeset =
        LabAudit.execution_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "session_id" => Ecto.UUID.generate(),
          "action" => "execution_completed",
          "metadata" => %{}
        })

      refute changeset.valid?
    end

    test "validates execution_failed metadata" do
      changeset =
        LabAudit.execution_changeset(%LabAudit{}, %{
          "user_id" => Ecto.UUID.generate(),
          "session_id" => Ecto.UUID.generate(),
          "action" => "execution_failed",
          "metadata" => %{}
        })

      refute changeset.valid?
    end
  end

  describe "metadata functions" do
    test "classification_levels returns valid levels" do
      levels = LabAudit.classification_levels()
      assert is_list(levels)
      assert length(levels) == 5
    end

    test "common_actions returns all actions" do
      actions = LabAudit.common_actions()
      assert is_list(actions)
      assert "session_created" in actions
      assert "execution_started" in actions
      assert "unauthorized_access" in actions
    end

    test "security_action? identifies security actions" do
      assert LabAudit.security_action?("unauthorized_access")
      assert LabAudit.security_action?("security_violation")
      assert LabAudit.security_action?("permission_denied")
      assert LabAudit.security_action?("quota_exceeded")
      refute LabAudit.security_action?("session_created")
    end

    test "session_action? identifies session actions" do
      assert LabAudit.session_action?("session_created")
      assert LabAudit.session_action?("session_terminated")
      assert LabAudit.session_action?("session_paused")
      assert LabAudit.session_action?("session_resumed")
      refute LabAudit.session_action?("execution_started")
      refute LabAudit.session_action?("user_login")
    end

    test "execution_action? identifies execution actions" do
      assert LabAudit.execution_action?("execution_started")
      assert LabAudit.execution_action?("execution_completed")
      assert LabAudit.execution_action?("execution_failed")
      assert LabAudit.execution_action?("execution_timeout")
      refute LabAudit.execution_action?("session_created")
    end
  end

  describe "create_session_audit/4" do
    test "creates session audit changeset" do
      session = %{
        id: Ecto.UUID.generate(),
        lab_type: "lean4",
        classification_level: "confidential"
      }

      user = %{id: Ecto.UUID.generate()}

      changeset = LabAudit.create_session_audit(session, user, "session_created")
      assert changeset.valid?
    end

    test "creates session audit with additional metadata" do
      session = %{
        id: Ecto.UUID.generate(),
        lab_type: "playbook",
        classification_level: "public"
      }

      user = %{id: Ecto.UUID.generate()}

      changeset =
        LabAudit.create_session_audit(session, user, "session_terminated", %{
          "duration_seconds" => 3600
        })

      assert changeset.valid?
    end
  end

  describe "create_execution_audit/4" do
    test "creates execution audit changeset" do
      execution = %{
        id: Ecto.UUID.generate(),
        session_id: Ecto.UUID.generate(),
        execution_type: "lean4_check"
      }

      user = %{id: Ecto.UUID.generate()}

      changeset =
        LabAudit.create_execution_audit(execution, user, "execution_started", %{
          "execution_type" => "lean4_check",
          "execution_id" => execution.id
        })

      assert changeset.valid?
    end
  end

  describe "create_security_audit/5" do
    test "creates security audit changeset" do
      user = %{id: Ecto.UUID.generate()}

      changeset =
        LabAudit.create_security_audit(
          user,
          "unauthorized_access",
          %{"attempted_resource" => "session_123"},
          "192.168.1.100",
          "Mozilla/5.0"
        )

      assert changeset.valid?
    end
  end
end
