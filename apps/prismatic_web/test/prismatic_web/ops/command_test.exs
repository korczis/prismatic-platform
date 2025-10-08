defmodule PrismaticWeb.Ops.CommandTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Ops.Command

  describe "json_schema/0" do
    test "loads and resolves JSON schema successfully" do
      schema = Command.json_schema()
      assert is_map(schema)
      assert schema["title"] == "RVE Command Schema"
    end
  end

  describe "validate_json/1" do
    test "validates correct command JSON" do
      valid_command = %{
        "id" => Ecto.UUID.generate(),
        "created_by" => "test_operator",
        "created_at" => DateTime.to_iso8601(DateTime.utc_now()),
        "intent" => "rve.generate_report",
        "priority" => "medium",
        "target" => %{
          "service" => "rve",
          "endpoint" => "/v1/reports/generate",
          "method" => "POST"
        },
        "payload" => %{
          "subject" => "Test Subject",
          "scope" => "public_records"
        },
        "dry_run" => true,
        "policy_tags" => ["osint", "no-pii"],
        "approval" => %{
          "required" => true,
          "approved_by" => nil,
          "approved_at" => nil,
          "signature" => nil
        },
        "audit_meta" => %{
          "correlation_id" => Ecto.UUID.generate(),
          "ttl_seconds" => 3600,
          "replay_seed" => "test_seed_123"
        }
      }

      assert {:ok, ^valid_command} = Command.validate_json(valid_command)
    end

    test "rejects command with missing required fields" do
      invalid_command = %{
        "intent" => "rve.generate_report"
        # Missing other required fields
      }

      assert {:error, errors} = Command.validate_json(invalid_command)
      assert is_list(errors)
      assert length(errors) > 0
    end

    test "rejects command with invalid priority" do
      command = Map.put(valid_command_base(), "priority", "invalid_priority")

      assert {:error, errors} = Command.validate_json(command)
      assert Enum.any?(errors, &String.contains?(&1, "priority"))
    end

    test "rejects command with invalid intent format" do
      command = Map.put(valid_command_base(), "intent", "invalid-intent-format")

      assert {:error, errors} = Command.validate_json(command)
      assert Enum.any?(errors, &String.contains?(&1, "intent"))
    end

    test "rejects command with invalid policy tags" do
      command = Map.put(valid_command_base(), "policy_tags", ["invalid_tag"])

      assert {:error, errors} = Command.validate_json(command)
      assert Enum.any?(errors, &String.contains?(&1, "policy_tags"))
    end

    test "rejects non-map input" do
      assert {:error, ["Command must be a JSON object"]} = Command.validate_json("not a map")
    end
  end

  describe "new_command/1" do
    test "generates command with default values" do
      attrs = %{
        "intent" => "rve.generate_report",
        "priority" => "low",
        "created_by" => "test_user"
      }

      command = Command.new_command(attrs)

      assert command["id"]
      assert command["created_at"]
      assert command["dry_run"] == true
      assert command["approval"]["required"] == true
      assert command["audit_meta"]["correlation_id"]
      assert command["audit_meta"]["ttl_seconds"] == 3600
      assert command["audit_meta"]["replay_seed"]
      assert command["status"] == "PREPARED"
    end

    test "merges provided attributes with defaults" do
      attrs = %{
        "intent" => "rve.generate_report",
        "dry_run" => false,
        "audit_meta" => %{"ttl_seconds" => 7200}
      }

      command = Command.new_command(attrs)

      assert command["intent"] == "rve.generate_report"
      assert command["dry_run"] == false
      assert command["audit_meta"]["ttl_seconds"] == 7200
      # Should still have other default audit_meta fields
      assert command["audit_meta"]["correlation_id"]
    end
  end

  describe "requires_approval?/1" do
    test "returns true for high priority commands" do
      command = %{priority: :high, policy_tags: ["safe"]}
      assert Command.requires_approval?(command)
    end

    test "returns true for critical priority commands" do
      command = %{priority: :critical, policy_tags: ["safe"]}
      assert Command.requires_approval?(command)
    end

    test "returns true for commands with sensitive policy tags" do
      command = %{priority: :low, policy_tags: ["pii-check"]}
      assert Command.requires_approval?(command)

      command = %{priority: :low, policy_tags: ["legal-review"]}
      assert Command.requires_approval?(command)

      command = %{priority: :low, policy_tags: ["compliance-required"]}
      assert Command.requires_approval?(command)
    end

    test "returns false for low priority commands with safe tags" do
      command = %{priority: :low, policy_tags: ["safe", "osint"]}
      refute Command.requires_approval?(command)
    end
  end

  describe "required_approvers/1" do
    test "returns correct number of approvers for each priority" do
      assert Command.required_approvers(%{priority: :low}) == 1
      assert Command.required_approvers(%{priority: :medium}) == 1
      assert Command.required_approvers(%{priority: :high}) == 2
      assert Command.required_approvers(%{priority: :critical}) == 3
    end
  end

  describe "expired?/1" do
    test "returns false for non-expired command" do
      command = %{
        inserted_at: DateTime.utc_now(),
        audit_meta: %{"ttl_seconds" => 3600}
      }

      refute Command.expired?(command)
    end

    test "returns true for expired command" do
      command = %{
        inserted_at: DateTime.add(DateTime.utc_now(), -7200, :second),
        audit_meta: %{"ttl_seconds" => 3600}
      }

      assert Command.expired?(command)
    end
  end

  describe "changeset/2" do
    test "creates valid changeset with correct attributes" do
      attrs = %{
        created_by: "test_user",
        intent: "rve.generate_report",
        priority: :medium,
        target: %{
          "service" => "rve",
          "endpoint" => "/v1/reports/generate",
          "method" => "POST"
        },
        payload: %{"subject" => "Test"},
        dry_run: true,
        policy_tags: ["osint", "safe"],
        approval: %{"required" => true},
        audit_meta: %{
          "correlation_id" => Ecto.UUID.generate(),
          "ttl_seconds" => 3600,
          "replay_seed" => "test"
        }
      }

      changeset = Command.changeset(%Command{}, attrs)
      assert changeset.valid?
    end

    test "validates required fields" do
      changeset = Command.changeset(%Command{}, %{})
      refute changeset.valid?

      required_fields = [
        :created_by,
        :intent,
        :priority,
        :target,
        :payload,
        :dry_run,
        :policy_tags,
        :approval,
        :audit_meta
      ]

      Enum.each(required_fields, fn field ->
        assert Keyword.has_key?(changeset.errors, field)
      end)
    end

    test "validates intent format" do
      attrs = Map.put(valid_changeset_attrs(), :intent, "invalid_format")
      changeset = Command.changeset(%Command{}, attrs)

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :intent)
    end

    test "validates target structure" do
      attrs = Map.put(valid_changeset_attrs(), :target, %{"invalid" => "target"})
      changeset = Command.changeset(%Command{}, attrs)

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :target)
    end

    test "validates policy tags" do
      attrs = Map.put(valid_changeset_attrs(), :policy_tags, ["invalid_tag"])
      changeset = Command.changeset(%Command{}, attrs)

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :policy_tags)
    end
  end

  # Helper functions

  defp valid_command_base do
    %{
      "id" => Ecto.UUID.generate(),
      "created_by" => "test_operator",
      "created_at" => DateTime.to_iso8601(DateTime.utc_now()),
      "intent" => "rve.generate_report",
      "priority" => "medium",
      "target" => %{
        "service" => "rve",
        "endpoint" => "/v1/reports/generate",
        "method" => "POST"
      },
      "payload" => %{
        "subject" => "Test Subject"
      },
      "dry_run" => true,
      "policy_tags" => ["osint", "safe"],
      "approval" => %{
        "required" => true,
        "approved_by" => nil,
        "approved_at" => nil,
        "signature" => nil
      },
      "audit_meta" => %{
        "correlation_id" => Ecto.UUID.generate(),
        "ttl_seconds" => 3600,
        "replay_seed" => "test_seed"
      }
    }
  end

  defp valid_changeset_attrs do
    %{
      created_by: "test_user",
      intent: "rve.generate_report",
      priority: :medium,
      target: %{
        "service" => "rve",
        "endpoint" => "/v1/reports/generate",
        "method" => "POST"
      },
      payload: %{"subject" => "Test"},
      dry_run: true,
      policy_tags: ["osint", "safe"],
      approval: %{"required" => true},
      audit_meta: %{
        "correlation_id" => Ecto.UUID.generate(),
        "ttl_seconds" => 3600,
        "replay_seed" => "test"
      }
    }
  end
end
