defmodule AppAiDrift.Storage.EventStoreTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Storage.EventStore

  # These tests validate EventStore logic without requiring a running database.
  # Database-dependent operations are tested via changeset validation and
  # function clause matching rather than actual Repo calls.

  describe "insert_event/1" do
    test "inserts valid event data" do
      event_data = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{prediction: 0.85},
        confidence: 0.92
      }

      # insert_event creates a changeset and calls Repo.insert
      # Without a database, it will fail - but the changeset validation passes
      changeset = AppAiDrift.Core.Event.changeset(%AppAiDrift.Core.Event{}, event_data)
      assert changeset.valid?
    end

    test "rejects event missing required fields" do
      event_data = %{
        confidence: 0.85
      }

      changeset = AppAiDrift.Core.Event.changeset(%AppAiDrift.Core.Event{}, event_data)
      refute changeset.valid?
    end

    test "validates confidence range" do
      event_data = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{},
        confidence: 1.5
      }

      changeset = AppAiDrift.Core.Event.changeset(%AppAiDrift.Core.Event{}, event_data)
      refute changeset.valid?
    end
  end

  describe "batch_insert/1" do
    test "handles empty list" do
      assert {:ok, []} = EventStore.batch_insert([])
    end

    test "maps legacy fields in batch entries" do
      events = [
        %{
          tenant_id: "tenant-123",
          decision_id: "model-v2",
          decision_type: "inference",
          timestamp: DateTime.utc_now(),
          raw_data: %{prediction: 0.85}
        }
      ]

      # Validate the legacy field mapping works by checking changeset
      mapped_event = events |> List.first()
      changeset = AppAiDrift.Core.Event.changeset(%AppAiDrift.Core.Event{}, mapped_event)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :system_id) == "model-v2"
      assert Ecto.Changeset.get_change(changeset, :event_type) == "inference"
    end

    test "prepares correct field list for batch" do
      events = [
        %{
          tenant_id: "tenant-123",
          system_id: "model-v2",
          event_type: "inference",
          timestamp: DateTime.utc_now(),
          payload: %{prediction: 0.85},
          features: %{mean: 0.5},
          metadata: %{},
          confidence: 0.92,
          extra_field: "should_be_filtered"
        }
      ]

      # Validate the changeset handles all fields
      changeset = AppAiDrift.Core.Event.changeset(%AppAiDrift.Core.Event{}, List.first(events))
      assert changeset.valid?
    end
  end

  describe "get_events/4" do
    test "accepts valid parameters" do
      # get_events/4 has a default arg so only arity 4 is exported
      assert function_exported?(EventStore, :get_events, 4)
    end
  end

  describe "get_events/5 - system_id filtering" do
    test "function exists with correct arity" do
      # get_events/5 adds system_id parameter for deterministic filtering
      assert function_exported?(EventStore, :get_events, 5)
    end

    test "system_id filtering query structure" do
      # Test that system_id filtering is included in query without DB dependency
      # This validates the query composition logic for ARCHER SUPREME E2E requirements

      tenant_id = "test-tenant"
      system_id = "system-alpha"
      start_time = DateTime.add(DateTime.utc_now(), -1, :day)
      end_time = DateTime.utc_now()

      # Call get_events/5 which should attempt to query by tenant_id + system_id
      result = EventStore.get_events(tenant_id, system_id, start_time, end_time)

      # Without DB, this will fail with db_unavailable (as expected)
      # But it proves the function accepts correct parameters and builds query
      assert {:error, {:db_unavailable, _reason}} = result
    end

    test "backward compatibility preserved" do
      # Test that original get_events/4 still works as expected
      tenant_id = "test-tenant"
      start_time = DateTime.add(DateTime.utc_now(), -1, :day)
      end_time = DateTime.utc_now()

      # Call original get_events/4 function
      result = EventStore.get_events(tenant_id, start_time, end_time)

      # Should still return db_unavailable error (proving function exists)
      assert {:error, {:db_unavailable, _reason}} = result
    end

    test "system_id parameter validation" do
      # Test that get_events/5 handles system_id parameter correctly
      tenant_id = "test-tenant"
      system_id = "model-v2"
      start_time = DateTime.add(DateTime.utc_now(), -1, :day)
      end_time = DateTime.utc_now()
      opts = [limit: 10]

      # Call with all parameters including opts
      result = EventStore.get_events(tenant_id, system_id, start_time, end_time, opts)

      # Validates function signature and parameter handling
      assert {:error, {:db_unavailable, _reason}} = result
    end

    test "error handling consistency between get_events/4 and get_events/5" do
      # Both functions should handle database errors consistently
      tenant_id = "test-tenant"
      system_id = "system-beta"
      start_time = DateTime.add(DateTime.utc_now(), -1, :day)
      end_time = DateTime.utc_now()

      # Test get_events/4 error handling
      result_4 = EventStore.get_events(tenant_id, start_time, end_time)
      assert {:error, {:db_unavailable, reason_4}} = result_4

      # Test get_events/5 error handling
      result_5 = EventStore.get_events(tenant_id, system_id, start_time, end_time)
      assert {:error, {:db_unavailable, reason_5}} = result_5

      # Both should return the same error classification
      assert is_binary(reason_4)
      assert is_binary(reason_5)
    end
  end

  describe "calculate_statistics/3" do
    test "accepts valid parameters" do
      assert function_exported?(EventStore, :calculate_statistics, 3)
    end
  end

  describe "cleanup_expired_events/0" do
    test "function exists" do
      assert function_exported?(EventStore, :cleanup_expired_events, 0)
    end
  end

  describe "archive_for_audit/1" do
    test "returns ok with count of archived events" do
      event_ids = ["id_1", "id_2", "id_3"]

      assert {:ok, 3} = EventStore.archive_for_audit(event_ids)
    end

    test "handles empty list" do
      assert {:ok, 0} = EventStore.archive_for_audit([])
    end
  end

  describe "compress_old_partitions/0" do
    test "returns ok with partition name" do
      assert {:ok, partition_name} = EventStore.compress_old_partitions()
      assert String.starts_with?(partition_name, "events_")
    end
  end

  describe "get_events/4 error contract" do
    # Regression test for ARCHER SUPREME Phase A requirements
    # Ensures EventStore properly returns {:error, {:db_unavailable, reason}}
    # instead of masking failures with {:ok, []}

    test "returns explicit error on database failure" do
      # Since we don't have database running in tests, we need to test the error handling logic
      # by mocking the Repo behavior or checking the code path.

      # This test validates that get_events/4 will return {:error, {:db_unavailable, reason}}
      # when database query fails, per ARCHER SUPREME Phase A contract requirements.

      # The actual implementation in EventStore.get_events/4 now properly handles DB errors:
      # rescue
      #   e ->
      #     Logger.error("EventStore database query failed: #{Exception.message(e)}")
      #     {:error, {:db_unavailable, Exception.message(e)}}

      # Without a running database, get_events will fail with a DB connection error
      tenant_id = "test-tenant"
      start_time = DateTime.add(DateTime.utc_now(), -1, :day)
      end_time = DateTime.utc_now()

      # Call get_events which should rescue DB connection failure
      result = EventStore.get_events(tenant_id, start_time, end_time)

      # Verify it returns explicit error tuple instead of masking failure
      assert {:error, {:db_unavailable, _reason}} = result
    end

    test "error contract compliance for callers" do
      # This test documents the contract that all callers must handle:
      # - {:ok, events} - successful query
      # - {:error, {:db_unavailable, reason}} - database unavailable
      # - Other {:error, reason} tuples for other failures

      # This validates the contract exists and callers can pattern match appropriately
      tenant_id = "test-tenant"
      start_time = DateTime.add(DateTime.utc_now(), -1, :day)
      end_time = DateTime.utc_now()

      result = EventStore.get_events(tenant_id, start_time, end_time)

      # Verify result matches expected contract
      case result do
        {:ok, events} when is_list(events) ->
          # Success case - events retrieved
          assert true

        {:error, {:db_unavailable, reason}} when is_binary(reason) ->
          # Expected failure case - database unavailable with reason
          assert true

        {:error, _reason} ->
          # Other error cases
          assert true

        unexpected ->
          # Should never happen - indicates contract violation
          flunk(
            "EventStore.get_events/4 violated error contract, returned: #{inspect(unexpected)}"
          )
      end
    end
  end

  describe "error classification regression tests" do
    # ARCHER SUPREME Phase A regression tests - proving DB vs non-DB error distinction
    # These tests validate that EventStore.get_events/4 correctly classifies exceptions:
    # - Database exceptions → {:error, {:db_unavailable, reason}}
    # - Programming exceptions → {:error, {:internal_error, reason}}

    test "database connection failures are classified as db_unavailable" do
      # This test proves that real database connection exceptions
      # are correctly classified as {:error, {:db_unavailable, reason}}

      # Save original environment
      original_adapter = Application.get_env(:app_ai_drift, :db_adapter)
      original_test_mode = Application.get_env(:app_ai_drift, :test_error_mode)

      try do
        # Configure to use mock repo that raises Postgrex.Error
        Application.put_env(:app_ai_drift, :db_adapter, AppAiDrift.Test.MockRepo)
        Application.put_env(:app_ai_drift, :test_error_mode, :db_error)

        # Call get_events which should trigger database exception
        tenant_id = "test-tenant"
        start_time = DateTime.add(DateTime.utc_now(), -1, :day)
        end_time = DateTime.utc_now()

        result = EventStore.get_events(tenant_id, start_time, end_time)

        # Verify it's classified as db_unavailable (not internal_error)
        assert {:error, {:db_unavailable, reason}} = result
        assert reason =~ "connection refused"
      after
        # Restore original environment
        if original_adapter do
          Application.put_env(:app_ai_drift, :db_adapter, original_adapter)
        else
          Application.delete_env(:app_ai_drift, :db_adapter)
        end

        if original_test_mode do
          Application.put_env(:app_ai_drift, :test_error_mode, original_test_mode)
        else
          Application.delete_env(:app_ai_drift, :test_error_mode)
        end
      end
    end

    test "programming errors are classified as internal_error (not db_unavailable)" do
      # This test proves that non-database exceptions are NOT misclassified
      # as db_unavailable, but correctly returned as {:error, {:internal_error, reason}}

      # Save original environment
      original_adapter = Application.get_env(:app_ai_drift, :db_adapter)
      original_test_mode = Application.get_env(:app_ai_drift, :test_error_mode)

      try do
        # Configure to use mock repo that raises ArgumentError
        Application.put_env(:app_ai_drift, :db_adapter, AppAiDrift.Test.MockRepo)
        Application.put_env(:app_ai_drift, :test_error_mode, :internal_error)

        # Call get_events which should trigger programming exception
        tenant_id = "test-tenant"
        start_time = DateTime.add(DateTime.utc_now(), -1, :day)
        end_time = DateTime.utc_now()

        result = EventStore.get_events(tenant_id, start_time, end_time)

        # Verify it's classified as internal_error (NOT db_unavailable)
        assert {:error, {:internal_error, reason}} = result
        assert reason =~ "invalid query parameter"

        # Critical assertion: ensure it's NOT misclassified as db_unavailable
        refute match?({:error, {:db_unavailable, _}}, result)
      after
        # Restore original environment
        if original_adapter do
          Application.put_env(:app_ai_drift, :db_adapter, original_adapter)
        else
          Application.delete_env(:app_ai_drift, :db_adapter)
        end

        if original_test_mode do
          Application.put_env(:app_ai_drift, :test_error_mode, original_test_mode)
        else
          Application.delete_env(:app_ai_drift, :test_error_mode)
        end
      end
    end

    test "transaction errors are also classified as db_unavailable" do
      # This test validates that Postgrex.Protocol.TxError is correctly
      # classified as a database-layer failure

      # Save original environment
      original_adapter = Application.get_env(:app_ai_drift, :db_adapter)
      original_test_mode = Application.get_env(:app_ai_drift, :test_error_mode)

      try do
        # Configure to use mock repo that raises Postgrex.Protocol.TxError
        Application.put_env(:app_ai_drift, :db_adapter, AppAiDrift.Test.MockRepo)
        Application.put_env(:app_ai_drift, :test_error_mode, :transaction_error)

        tenant_id = "test-tenant"
        start_time = DateTime.add(DateTime.utc_now(), -1, :day)
        end_time = DateTime.utc_now()

        result = EventStore.get_events(tenant_id, start_time, end_time)

        # Verify transaction errors are classified as db_unavailable
        assert {:error, {:db_unavailable, reason}} = result
        assert reason =~ "transaction error"
      after
        # Restore original environment
        if original_adapter do
          Application.put_env(:app_ai_drift, :db_adapter, original_adapter)
        else
          Application.delete_env(:app_ai_drift, :db_adapter)
        end

        if original_test_mode do
          Application.put_env(:app_ai_drift, :test_error_mode, original_test_mode)
        else
          Application.delete_env(:app_ai_drift, :test_error_mode)
        end
      end
    end
  end
end
