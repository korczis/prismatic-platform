defmodule PerimeterStandalone.DiscoverySchemaTest do
  @moduledoc """
  Unit tests for Discovery Ecto schema and changeset validations.
  """

  use ExUnit.Case, async: true

  alias PerimeterStandalone.Discovery

  @valid_attrs %{
    discovery_id: "disc_abc123",
    domain: "example.com",
    status: "completed",
    started_at: ~U[2026-02-03 20:00:00.000000Z],
    completed_at: ~U[2026-02-03 20:01:00.000000Z],
    dns_analysis: %{"a_records" => ["1.2.3.4"]},
    tls_analysis: %{"protocol_version" => "TLSv1.3"},
    http_analysis: %{"status_code" => 200}
  }

  describe "changeset/2" do
    test "valid attributes produce valid changeset" do
      changeset = Discovery.changeset(%Discovery{}, @valid_attrs)
      assert changeset.valid?
    end

    test "discovery_id is required" do
      attrs = Map.delete(@valid_attrs, :discovery_id)
      changeset = Discovery.changeset(%Discovery{}, attrs)
      refute changeset.valid?
      assert {:discovery_id, _} = hd(changeset.errors)
    end

    test "domain is required" do
      attrs = Map.delete(@valid_attrs, :domain)
      changeset = Discovery.changeset(%Discovery{}, attrs)
      refute changeset.valid?
      assert {:domain, _} = hd(changeset.errors)
    end

    test "status defaults to pending when not provided" do
      attrs = Map.delete(@valid_attrs, :status)
      changeset = Discovery.changeset(%Discovery{}, attrs)
      # Status defaults to "pending" in the schema, so changeset is still valid
      assert changeset.valid?
    end

    test "status must be valid value" do
      attrs = Map.put(@valid_attrs, :status, "invalid_status")
      changeset = Discovery.changeset(%Discovery{}, attrs)
      refute changeset.valid?
    end

    test "valid statuses are accepted" do
      for status <- ["pending", "running", "completed", "failed"] do
        attrs = Map.put(@valid_attrs, :status, status)
        changeset = Discovery.changeset(%Discovery{}, attrs)
        assert changeset.valid?, "Status '#{status}' should be valid"
      end
    end

    test "analysis fields default to empty maps" do
      attrs = %{discovery_id: "disc_test", domain: "test.com", status: "pending"}
      changeset = Discovery.changeset(%Discovery{}, attrs)
      assert changeset.valid?
    end

    test "error_message can be nil" do
      changeset = Discovery.changeset(%Discovery{}, @valid_attrs)
      assert changeset.valid?
      assert is_nil(Ecto.Changeset.get_field(changeset, :error_message))
    end

    test "error_message accepts string" do
      attrs = Map.put(@valid_attrs, :error_message, "Network timeout")
      changeset = Discovery.changeset(%Discovery{}, attrs)
      assert changeset.valid?
    end
  end
end
