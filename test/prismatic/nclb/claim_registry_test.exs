defmodule Prismatic.NCLB.ClaimRegistryTest do
  use ExUnit.Case, async: false

  alias Prismatic.NCLB.ClaimRegistry
  alias Prismatic.NCLB.ClaimRegistry.Claim

  describe "ClaimRegistry" do
    setup do
      # Start the GenServer for testing
      {:ok, pid} = ClaimRegistry.start_link()

      on_exit(fn ->
        if Process.alive?(pid) do
          GenServer.stop(pid)
        end
      end)

      %{pid: pid}
    end

    test "starts successfully and registers built-in claims" do
      # Wait a moment for built-in claims to be registered
      Process.sleep(1000)

      summary = ClaimRegistry.get_validation_summary()
      assert summary.total_claims > 0
      # Should have at least the built-in claims
      assert summary.total_claims >= 15
    end

    test "register_claim adds new claims successfully" do
      claim = %Claim{
        id: "test_claim",
        category: :capacity,
        type: :agent_count,
        description: "Test claim for unit testing",
        claimed_value: 42,
        evidence_sources: ["TestCollector"],
        validation_status: :pending,
        location: "test_file.md",
        criticality: :medium,
        auto_update: true
      }

      assert {:ok, "test_claim"} = ClaimRegistry.register_claim(claim)

      # Verify claim was stored
      assert {:ok, stored_claim} = ClaimRegistry.get_claim("test_claim")
      assert stored_claim.id == "test_claim"
      assert stored_claim.category == :capacity
      assert stored_claim.claimed_value == 42
    end

    test "register_claim with simple parameters works" do
      assert {:ok, "simple_test"} =
               ClaimRegistry.register_claim(
                 "simple_test",
                 :performance,
                 :response_time,
                 "Simple test claim",
                 "< 100ms",
                 ["TestCollector"]
               )

      assert {:ok, claim} = ClaimRegistry.get_claim("simple_test")
      assert claim.category == :performance
      assert claim.type == :response_time
      assert claim.claimed_value == "< 100ms"
    end

    test "get_claim returns error for non-existent claims" do
      assert {:error, :not_found} = ClaimRegistry.get_claim("non_existent_claim")
    end

    test "get_claims_by_category filters claims correctly" do
      # Register claims in different categories
      ClaimRegistry.register_claim("capacity_test", :capacity, :agent_count, "Capacity test", 10, ["Test"])

      ClaimRegistry.register_claim("performance_test", :performance, :response_time, "Performance test", "10ms", [
        "Test"
      ])

      capacity_claims = ClaimRegistry.get_claims_by_category(:capacity)
      performance_claims = ClaimRegistry.get_claims_by_category(:performance)

      # Should have at least our test claims plus built-ins
      refute Enum.empty?(capacity_claims)
      refute Enum.empty?(performance_claims)

      # All capacity claims should be capacity category
      Enum.each(capacity_claims, fn claim ->
        assert claim.category == :capacity
      end)

      # All performance claims should be performance category
      Enum.each(performance_claims, fn claim ->
        assert claim.category == :performance
      end)
    end

    test "get_claims_by_status filters claims correctly" do
      # Register a test claim
      ClaimRegistry.register_claim("status_test", :quality, :code_quality, "Status test", 95, ["Test"])

      pending_claims = ClaimRegistry.get_claims_by_status(:pending)
      refute Enum.empty?(pending_claims)

      # Find our test claim
      test_claim = Enum.find(pending_claims, fn claim -> claim.id == "status_test" end)
      assert test_claim != nil
      assert test_claim.validation_status == :pending
    end

    test "update_claim modifies existing claims" do
      # Register initial claim
      ClaimRegistry.register_claim("update_test", :capacity, :apps, "Update test", 100, ["Test"])

      # Update the claim
      updates = %{
        claimed_value: 150,
        validation_status: :valid,
        validation_errors: []
      }

      assert {:ok, updated_claim} = ClaimRegistry.update_claim("update_test", updates)
      assert updated_claim.claimed_value == 150
      assert updated_claim.validation_status == :valid

      # Verify persistence
      assert {:ok, retrieved_claim} = ClaimRegistry.get_claim("update_test")
      assert retrieved_claim.claimed_value == 150
    end

    test "update_claim returns error for non-existent claims" do
      updates = %{claimed_value: 999}
      assert {:error, :not_found} = ClaimRegistry.update_claim("non_existent", updates)
    end

    test "get_claims_by_location filters by location" do
      # Register claims with different locations
      ClaimRegistry.register_claim("loc_test1", :capacity, :apps, "Location test 1", 10, ["Test"], location: "file1.md")
      ClaimRegistry.register_claim("loc_test2", :capacity, :apps, "Location test 2", 20, ["Test"], location: "file2.md")
      ClaimRegistry.register_claim("loc_test3", :capacity, :apps, "Location test 3", 30, ["Test"], location: "file1.md")

      file1_claims = ClaimRegistry.get_claims_by_location("file1.md")
      assert length(file1_claims) >= 2

      file2_claims = ClaimRegistry.get_claims_by_location("file2.md")
      refute Enum.empty?(file2_claims)

      # All file1 claims should have correct location
      Enum.each(file1_claims, fn claim ->
        assert claim.location == "file1.md"
      end)
    end

    # Regression: a constructed `%Claim{field: value}` used directly as an
    # :ets.match_object/2 pattern fills every other field with its defstruct
    # default (nil), which :ets treats as a literal — so fully-populated claims
    # (the only kind register_claim/7 produces) never matched and the getters
    # returned []. The match pattern must wildcard unspecified fields instead.
    test "category/status/location getters match fully-populated claims (ETS wildcard regression)" do
      ClaimRegistry.register_claim(
        "regression_full",
        :quality,
        :code_quality,
        "Fully populated claim",
        95,
        ["RegressionCollector"],
        location: "lib/regression.ex",
        criticality: :high
      )

      assert Enum.any?(
               ClaimRegistry.get_claims_by_category(:quality),
               &(&1.id == "regression_full")
             )

      assert Enum.any?(
               ClaimRegistry.get_claims_by_status(:pending),
               &(&1.id == "regression_full")
             )

      assert Enum.any?(
               ClaimRegistry.get_claims_by_location("lib/regression.ex"),
               &(&1.id == "regression_full")
             )
    end

    test "validate_claims triggers validation process" do
      # Register a test claim
      ClaimRegistry.register_claim("validation_test", :capacity, :apps, "Validation test", 50, ["Test"])

      # This should trigger validation (though it may not complete immediately)
      ClaimRegistry.validate_claims("validation_test")

      # Just verify the call doesn't crash - actual validation is tested in integration
      :ok
    end

    test "subscription receives claim events" do
      ClaimRegistry.subscribe()

      # Register a claim to trigger event
      ClaimRegistry.register_claim("subscription_test", :capacity, :apps, "Subscription test", 75, ["Test"])

      # Should receive registration event
      assert_receive {:claim_registered, "subscription_test"}, 1000
    end

    test "get_validation_summary provides accurate statistics" do
      initial_summary = ClaimRegistry.get_validation_summary()
      initial_count = initial_summary.total_claims

      # Register several test claims
      ClaimRegistry.register_claim("summary_test1", :capacity, :apps, "Summary test 1", 10, ["Test"])
      ClaimRegistry.register_claim("summary_test2", :performance, :response_time, "Summary test 2", "10ms", ["Test"])

      # Wait a moment for registration
      Process.sleep(100)

      final_summary = ClaimRegistry.get_validation_summary()
      assert final_summary.total_claims >= initial_count + 2
      # Our new claims should be pending
      assert final_summary.pending >= 2

      # Verify structure
      assert is_number(final_summary.total_claims)
      assert is_number(final_summary.valid)
      assert is_number(final_summary.invalid)
      assert is_number(final_summary.pending)
      assert is_number(final_summary.validation_coverage)
    end
  end

  describe "claim validation" do
    setup do
      {:ok, _pid} = ClaimRegistry.start_link()
      :ok
    end

    test "validates claim structure correctly" do
      # Valid claim should succeed
      valid_claim = %Claim{
        id: "structure_test",
        category: :capacity,
        type: :agent_count,
        description: "Structure test",
        claimed_value: 100,
        evidence_sources: ["TestCollector"],
        validation_status: :pending,
        location: "test.md",
        criticality: :medium,
        auto_update: true
      }

      assert {:ok, _} = ClaimRegistry.register_claim(valid_claim)

      # Invalid claim with missing required fields should fail
      invalid_claim = %Claim{
        # Invalid empty ID
        id: "",
        category: :capacity,
        type: :agent_count,
        description: "Invalid test",
        claimed_value: 100,
        evidence_sources: ["TestCollector"],
        validation_status: :pending
      }

      assert {:error, _reason} = ClaimRegistry.register_claim(invalid_claim)
    end

    test "validates evidence sources correctly" do
      # Valid evidence sources
      assert {:ok, _} =
               ClaimRegistry.register_claim(
                 "evidence_test1",
                 :capacity,
                 :apps,
                 "Evidence test",
                 100,
                 ["Collector1", "Collector2"]
               )

      # Invalid evidence sources (not a list)
      claim = %Claim{
        id: "evidence_test2",
        category: :capacity,
        type: :apps,
        description: "Evidence test",
        claimed_value: 100,
        # Invalid
        evidence_sources: "NotAList",
        validation_status: :pending
      }

      assert {:error, _reason} = ClaimRegistry.register_claim(claim)
    end

    test "validates claim types for categories" do
      # Valid type for capacity category
      assert {:ok, _} =
               ClaimRegistry.register_claim(
                 "type_test1",
                 :capacity,
                 # Valid for capacity
                 :agent_count,
                 "Type test",
                 100,
                 ["Test"]
               )

      # Custom type should be allowed for unknown categories
      assert {:ok, _} =
               ClaimRegistry.register_claim(
                 "type_test2",
                 :custom_category,
                 :custom_type,
                 "Custom type test",
                 100,
                 ["Test"]
               )
    end
  end

  describe "claim discovery" do
    setup do
      {:ok, _pid} = ClaimRegistry.start_link()
      :ok
    end

    test "discover_claims_from_docs doesn't crash" do
      initial_summary = ClaimRegistry.get_validation_summary()

      # This may not discover anything in test environment, but should not crash
      ClaimRegistry.discover_claims_from_docs()

      # Give discovery time to complete
      Process.sleep(2000)

      final_summary = ClaimRegistry.get_validation_summary()

      # Discovery may or may not find claims, but should complete without error
      assert is_number(final_summary.total_claims)
      assert final_summary.total_claims >= initial_summary.total_claims
    end
  end

  describe "error handling" do
    setup do
      {:ok, _pid} = ClaimRegistry.start_link()
      :ok
    end

    test "handles duplicate claim IDs appropriately" do
      # Register first claim
      assert {:ok, _} = ClaimRegistry.register_claim("duplicate_test", :capacity, :apps, "First", 100, ["Test"])

      # Register duplicate ID - should overwrite or handle gracefully
      result = ClaimRegistry.register_claim("duplicate_test", :capacity, :apps, "Second", 200, ["Test"])

      # Should either succeed (overwrite) or return appropriate error
      case result do
        {:ok, _} ->
          # Verify the new value
          {:ok, claim} = ClaimRegistry.get_claim("duplicate_test")
          assert claim.claimed_value == 200

        {:error, _reason} ->
          # Should still have original value
          {:ok, claim} = ClaimRegistry.get_claim("duplicate_test")
          assert claim.claimed_value == 100
      end
    end

    test "rejects malformed claim data with a clear error" do
      # register_claim/1 only accepts a %Claim{} struct; a bare map has no
      # matching clause and raises FunctionClauseError (fail-fast at the
      # boundary rather than storing a malformed claim).
      malformed_claim = %{not_a_claim: true}

      assert_raise FunctionClauseError, fn ->
        ClaimRegistry.register_claim(malformed_claim)
      end
    end
  end
end
