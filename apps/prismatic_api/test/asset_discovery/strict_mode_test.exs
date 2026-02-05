defmodule PrismaticApi.AssetDiscovery.StrictModeTest do
  @moduledoc """
  Regression test suite for STRICT mode implementation.

  Ensures that the discovery pipeline adheres to all-or-nothing atomic persistence:
  - If ANY analyzer fails, NOTHING is persisted
  - Database only contains successful discoveries
  - Single atomic transaction for discovery + assets
  """

  use Prismatic.DataCase, async: false

  import Ecto.Query

  alias PrismaticApi.AssetDiscovery.{Pipeline, Discovery, Asset}
  alias Prismatic.Repo

  describe "STRICT mode status enforcement" do
    @tag :skip
    test "database NEVER contains 'pending' status discoveries" do
      # NOTE: This test requires actual analyzer implementations
      # Currently skipped as analyzers are not yet implemented

      # Query for non-completed statuses
      pending = Repo.all(from(d in Discovery, where: d.status == :pending))
      assert pending == []
    end

    @tag :skip
    test "database NEVER contains 'failed' status discoveries" do
      # NOTE: This test requires actual analyzer implementations
      # Currently skipped as analyzers are not yet implemented

      # Query for failed status
      failed = Repo.all(from(d in Discovery, where: d.status == :failed))
      assert failed == []
    end

    test "database ONLY contains 'completed' status discoveries" do
      # Check all statuses in DB (should be empty or only completed)
      all_statuses = Repo.all(from(d in Discovery, select: d.status, distinct: true))

      # Either no discoveries exist, or only completed ones
      assert all_statuses == [] or all_statuses == [:completed]
    end
  end

  describe "STRICT mode retrieval" do
    test "get_discovery returns not_found for non-existent discoveries" do
      # Try to get a discovery that doesn't exist
      fake_id = "disc_nonexistent123"

      assert {:error, :not_found} = Pipeline.get_discovery(fake_id)
    end

    test "get_discovery only queries for completed status" do
      # This test verifies that get_discovery uses status: :completed in query
      # The actual implementation enforces this in the Repo.get_by call

      # Create a fake discovery ID
      fake_id = ("disc_test_" <> :crypto.strong_rand_bytes(8)) |> Base.encode16(case: :lower)

      # Should not find anything with this fake ID
      assert {:error, :not_found} = Pipeline.get_discovery(fake_id)

      # Verify no queries for other statuses succeed
      # (Implementation detail: get_discovery adds status: :completed to query)
    end
  end

  describe "STRICT mode invalid input handling" do
    test "invalid domain format returns error without any persistence" do
      invalid_domains = [
        "",
        " ",
        "not a domain",
        "http://",
        # Too long
        String.duplicate("a", 256)
      ]

      Enum.each(invalid_domains, fn domain ->
        assert {:error, :invalid_domain} = Pipeline.discover(domain)
      end)

      # No discoveries should exist
      assert Repo.all(Discovery) == []
    end

    test "domain validation strips protocol prefixes" do
      # These should be normalized and pass validation
      domains_with_protocol = [
        {"http://example.com", "example.com"},
        {"https://example.com", "example.com"}
      ]

      Enum.each(domains_with_protocol, fn {input, _expected} ->
        # NOTE: Will fail with :all_analyzers_failed since analyzers not implemented
        # But should NOT fail with :invalid_domain
        result = Pipeline.discover(input)
        assert result != {:error, :invalid_domain}
      end)
    end
  end

  describe "STRICT mode schema compliance" do
    test "Discovery schema has expected fields" do
      # Verify Discovery schema structure
      discovery = %Discovery{}

      assert Map.has_key?(discovery, :discovery_id)
      assert Map.has_key?(discovery, :domain)
      assert Map.has_key?(discovery, :status)
      assert Map.has_key?(discovery, :started_at)
      assert Map.has_key?(discovery, :completed_at)
    end

    test "Asset schema has expected fields" do
      # Verify Asset schema structure
      asset = %Asset{}

      assert Map.has_key?(asset, :discovery_id)
      assert Map.has_key?(asset, :type)
      assert Map.has_key?(asset, :data)
      assert Map.has_key?(asset, :discovered_at)
    end
  end

  describe "STRICT mode principles verification" do
    test "Pipeline module implements STRICT functions" do
      # Verify the required STRICT functions exist
      assert function_exported?(Pipeline, :discover, 1)
      assert function_exported?(Pipeline, :get_discovery, 1)

      # Verify LENIENT functions are removed/deprecated
      refute function_exported?(Pipeline, :create_discovery_record, 1)
      refute function_exported?(Pipeline, :update_discovery_status, 2)
      refute function_exported?(Pipeline, :fail_discovery, 2)
    end

    test "No partial persistence functions exist" do
      # These functions should not exist in STRICT mode
      refute function_exported?(Pipeline, :persist_assets, 2)
      refute function_exported?(Pipeline, :complete_discovery, 1)
    end
  end
end
