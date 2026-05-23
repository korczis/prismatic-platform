defmodule Darwinization.Schemas.LineageSchemaTest do
  @moduledoc """
  Unit tests for Darwinization.Schemas.LineageSchema.

  Tests for Ecto schema validation, changeset creation,
  and conversion between schema and domain structs.
  """

  use ExUnit.Case

  alias Darwinization.Lineage
  alias Darwinization.Schemas.LineageSchema

  describe "changeset/2" do
    test "creates valid changeset with required fields" do
      attrs = %{
        lineage_id: "lin_test123",
        name: "email-investigation-v1",
        version: "1.0.0",
        task_type: "email_investigation",
        status: "active"
      }

      changeset = LineageSchema.changeset(%LineageSchema{}, attrs)

      assert changeset.valid?
      assert changeset.changes.lineage_id == "lin_test123"
      assert changeset.changes.name == "email-investigation-v1"
    end

    test "rejects invalid version format" do
      attrs = %{
        lineage_id: "lin_test123",
        name: "test",
        version: "invalid",
        task_type: "test",
        status: "active"
      }

      changeset = LineageSchema.changeset(%LineageSchema{}, attrs)

      assert not changeset.valid?
      assert Keyword.has_key?(changeset.errors, :version)
    end

    test "rejects invalid status" do
      attrs = %{
        lineage_id: "lin_test123",
        name: "test",
        version: "1.0.0",
        task_type: "test",
        status: "invalid_status"
      }

      changeset = LineageSchema.changeset(%LineageSchema{}, attrs)

      assert not changeset.valid?
      assert Keyword.has_key?(changeset.errors, :status)
    end

    test "requires lineage_id" do
      attrs = %{
        name: "test",
        version: "1.0.0",
        task_type: "test",
        status: "active"
      }

      changeset = LineageSchema.changeset(%LineageSchema{}, attrs)

      assert not changeset.valid?
      assert Keyword.has_key?(changeset.errors, :lineage_id)
    end
  end

  describe "to_domain/1" do
    test "converts schema to domain struct" do
      schema = %LineageSchema{
        lineage_id: "lin_123",
        name: "test-lineage",
        version: "1.0.0",
        origin: "root",
        task_type: "test_task",
        ir_case_ref: %{"type" => "workflow"},
        status: "active",
        metadata: %{"key" => "value"}
      }

      domain = LineageSchema.to_domain(schema)

      assert domain.id == "lin_123"
      assert domain.name == "test-lineage"
      assert domain.version == "1.0.0"
      assert domain.origin == "root"
      assert domain.task_type == "test_task"
      assert domain.status == :active
      assert domain.metadata == %{"key" => "value"}
    end

    test "defaults origin to 'root' when nil" do
      schema = %LineageSchema{
        lineage_id: "lin_123",
        name: "test",
        version: "1.0.0",
        origin: nil,
        task_type: "test",
        ir_case_ref: %{"type" => "workflow"},
        status: "active"
      }

      domain = LineageSchema.to_domain(schema)

      assert domain.origin == "root"
    end
  end

  describe "from_domain/1" do
    test "converts domain struct to schema attributes" do
      domain = %Lineage{
        id: "lin_123",
        name: "test-lineage",
        version: "1.0.0",
        origin: "parent",
        task_type: "test_task",
        ir_case_ref: %{"type" => "workflow", "steps" => []},
        status: :active,
        metadata: %{"key" => "value"}
      }

      attrs = LineageSchema.from_domain(domain)

      assert attrs.lineage_id == "lin_123"
      assert attrs.name == "test-lineage"
      assert attrs.version == "1.0.0"
      assert attrs.origin == "parent"
      assert attrs.task_type == "test_task"
      assert attrs.status == "active"
      assert attrs.metadata == %{"key" => "value"}
    end
  end

  describe "valid_statuses/0" do
    test "returns list of valid statuses" do
      statuses = LineageSchema.valid_statuses()

      assert "active" in statuses
      assert "experimental" in statuses
      assert "deprecated" in statuses
    end
  end
end
