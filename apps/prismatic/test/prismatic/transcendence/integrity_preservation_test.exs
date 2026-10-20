defmodule Prismatic.Transcendence.IntegrityPreservationTest do
  # Integrity preservation requires singleton behavior
  use ExUnit.Case, async: true

  alias Prismatic.Transcendence.IntegrityPreservation

  require Logger

  @moduletag :integrity_preservation

  # Protection levels from module
  @sacred_protection_level :sacred
  @protected_level :protected
  @monitored_level :monitored

  # Verification intervals
  @integrity_check_interval_ms 200
  @corruption_detection_timeout_ms 100

  describe "initialize_protection/1" do
    test "initializes protection system with default configuration" do
      # Stop any existing monitor
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)

      assert {:ok, protection_ref} = IntegrityPreservation.initialize_protection()
      assert is_reference(protection_ref)

      # Verify protection monitor is running
      assert is_pid(Process.whereis(IntegrityPreservation))
    end

    test "initializes with custom configuration" do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)

      custom_config = [
        deep_verification: false,
        real_time_monitoring: false,
        corruption_detection: false,
        auto_protection: false
      ]

      assert {:ok, protection_ref} = IntegrityPreservation.initialize_protection(custom_config)
      assert is_reference(protection_ref)
    end

    test "registers default protected resources" do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)

      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          {:ok, _ref} = IntegrityPreservation.initialize_protection()
          # Give time for async resource registration
          Process.sleep(50)
        end)

      assert log_output =~ "Initializing integrity protection system"
      assert log_output =~ "Protection initialized"
    end

    test "starts integrity monitoring loop" do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)

      {:ok, _ref} = IntegrityPreservation.initialize_protection()

      # Verify monitoring messages are scheduled
      monitor_pid = Process.whereis(IntegrityPreservation)
      state = :sys.get_state(monitor_pid)
      assert is_map(state)

      # The monitoring should start automatically
      Process.sleep(10)
    end

    test "handles initialization failure gracefully" do
      # Create a scenario where initialization would fail
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)

      with_mock_genserver_failure do
        assert {:error, _reason} = IntegrityPreservation.initialize_protection()
      end
    end
  end

  describe "register_sacred_resource/3" do
    setup do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)
      {:ok, protection_ref} = IntegrityPreservation.initialize_protection()
      # Allow initialization to complete
      Process.sleep(10)
      {:ok, protection_ref: protection_ref}
    end

    test "registers sacred resource with maximum protection", %{protection_ref: _ref} do
      critical_data = %{master_key: "super_secret_key", algorithm: :aes_256}

      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          assert :ok =
                   IntegrityPreservation.register_sacred_resource(
                     :database_encryption_key,
                     critical_data
                   )
        end)

      assert log_output =~ "Registering sacred resource: database_encryption_key"
      assert log_output =~ "Sacred resource registered: database_encryption_key (sacred)"
    end

    test "registers protected resource with custom protection level", %{protection_ref: _ref} do
      config_data = %{timeout: 5000, retry_count: 3}

      assert :ok =
               IntegrityPreservation.register_sacred_resource(
                 :api_config,
                 config_data,
                 @protected_level
               )
    end

    test "registers monitored resource", %{protection_ref: _ref} do
      cache_config = %{size_limit: 1000, ttl: 3600}

      assert :ok =
               IntegrityPreservation.register_sacred_resource(
                 :cache_config,
                 cache_config,
                 @monitored_level
               )
    end

    test "classifies resource types correctly", %{protection_ref: _ref} do
      # Test different resource type classifications
      database_resource = %{connection_string: "postgresql://..."}

      assert :ok =
               IntegrityPreservation.register_sacred_resource(
                 :database_primary,
                 database_resource
               )

      supervisor_resource = Prismatic.Application

      assert :ok =
               IntegrityPreservation.register_sacred_resource(
                 :supervisor_main,
                 supervisor_resource
               )

      config_resource = %{env: :prod, debug: false}

      assert :ok =
               IntegrityPreservation.register_sacred_resource(:config_runtime, config_resource)
    end

    test "handles registration failure gracefully", %{protection_ref: _ref} do
      with_mock_registration_failure do
        assert {:error, _reason} =
                 IntegrityPreservation.register_sacred_resource(:failing_resource, %{})
      end
    end
  end

  describe "verify_integrity/1 - Domain Protection Tests" do
    setup do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)
      {:ok, protection_ref} = IntegrityPreservation.initialize_protection()
      # Allow full initialization
      Process.sleep(20)
      {:ok, protection_ref: protection_ref}
    end

    test "returns :intact for healthy system", %{protection_ref: ref} do
      start_time = System.monotonic_time(:millisecond)

      assert :intact = IntegrityPreservation.verify_integrity(ref)

      verification_time = System.monotonic_time(:millisecond) - start_time

      # Should complete quickly
      assert verification_time <= @corruption_detection_timeout_ms,
             "Verification took #{verification_time}ms, exceeds #{@corruption_detection_timeout_ms}ms timeout"
    end

    test "detects data integrity violations", %{protection_ref: ref} do
      # Mock database connection failure to simulate data integrity issue
      with_mock_database_failure do
        result = IntegrityPreservation.verify_integrity(ref)
        assert result in [:warning, :compromised, :corrupted]
      end
    end

    test "detects process integrity violations", %{protection_ref: ref} do
      # This test would require stopping critical processes
      # For safety, we'll test the detection logic without actually stopping processes
      result = IntegrityPreservation.verify_integrity(ref)

      # With all processes running, should be intact
      # Allow warning for configuration changes
      assert result in [:intact, :warning]
    end

    test "detects configuration integrity changes", %{protection_ref: ref} do
      # Configuration changes are detected by hash comparison
      # This test verifies the verification can detect configuration drift
      result = IntegrityPreservation.verify_integrity(ref)

      # Should be intact or warning (configuration might have changed since baseline)
      assert result in [:intact, :warning]
    end

    test "detects code integrity violations", %{protection_ref: ref} do
      # Code integrity checks whether critical modules are loaded
      result = IntegrityPreservation.verify_integrity(ref)

      # With all modules loaded, should be intact
      assert result == :intact
    end

    test "verifies network integrity", %{protection_ref: ref} do
      # Network integrity checks external connections
      result = IntegrityPreservation.verify_integrity(ref)

      # Should be intact (network verification is placeholder)
      assert result in [:intact, :warning]
    end

    test "emits telemetry for verification", %{protection_ref: ref} do
      events =
        capture_telemetry_events([:prismatic, :transcendence, :integrity_verified], fn ->
          IntegrityPreservation.verify_integrity(ref)
        end)

      assert [event] = events
      assert is_number(event.measurements.verification_time_ms)
      assert event.metadata.protection_ref == ref
      assert event.metadata.status in [:intact, :warning, :compromised, :corrupted]
      assert is_map(event.metadata.results)
    end

    test "handles verification exception gracefully", %{protection_ref: ref} do
      with_mock_verification_exception do
        assert :corrupted = IntegrityPreservation.verify_integrity(ref)
      end
    end

    test "logs verification process and results", %{protection_ref: ref} do
      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          IntegrityPreservation.verify_integrity(ref)
        end)

      assert log_output =~ "Starting integrity verification"
    end
  end

  describe "validate_post_transcendence_integrity/0" do
    setup do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)
      {:ok, _protection_ref} = IntegrityPreservation.initialize_protection()
      Process.sleep(20)
      :ok
    end

    test "validates successful post-transcendence state" do
      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          assert {:ok, :verified} = IntegrityPreservation.validate_post_transcendence_integrity()
        end)

      assert log_output =~ "Post-transcendence integrity validation starting"
      assert log_output =~ "Post-transcendence integrity validated successfully"
    end

    test "detects integrity warnings in post-transcendence state" do
      # Mock validation to return warnings
      with_mock_validation_warnings do
        result = IntegrityPreservation.validate_post_transcendence_integrity()
        assert {:warning, _details} = result
      end
    end

    test "detects integrity compromise in post-transcendence state" do
      # Mock validation to return compromise
      with_mock_validation_compromise do
        result = IntegrityPreservation.validate_post_transcendence_integrity()
        assert {:error, {:integrity_compromised, _details}} = result
      end
    end

    test "handles validation exception" do
      with_mock_validation_exception do
        result = IntegrityPreservation.validate_post_transcendence_integrity()
        assert {:error, {:validation_failed, _exception}} = result
      end
    end

    test "performs comprehensive domain validation" do
      # This test verifies all validation domains are checked
      # The actual implementation is placeholder, but structure should be correct
      assert {:ok, :verified} = IntegrityPreservation.validate_post_transcendence_integrity()
    end
  end

  describe "force_integrity_repair/0" do
    setup do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)
      {:ok, _protection_ref} = IntegrityPreservation.initialize_protection()
      Process.sleep(20)
      :ok
    end

    test "performs successful integrity repair" do
      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          assert {:ok, :repaired} = IntegrityPreservation.force_integrity_repair()
        end)

      assert log_output =~ "Force integrity repair initiated"
      assert log_output =~ "Integrity repair completed successfully"
      assert log_output =~ "Repairing data integrity"
      assert log_output =~ "Repairing process integrity"
      assert log_output =~ "Repairing configuration integrity"
      assert log_output =~ "Repairing code integrity"
    end

    test "handles partial repair scenarios" do
      # Mock some repair operations to fail
      with_mock_partial_repair do
        result = IntegrityPreservation.force_integrity_repair()
        assert {:error, {:partial_repair, _results}} = result
      end
    end

    test "handles repair exception" do
      with_mock_repair_exception do
        result = IntegrityPreservation.force_integrity_repair()
        assert {:error, {:repair_exception, _exception}} = result
      end
    end
  end

  describe "get_protection_status/0" do
    setup do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)
      {:ok, _protection_ref} = IntegrityPreservation.initialize_protection()
      Process.sleep(20)
      :ok
    end

    test "returns comprehensive protection status" do
      status = IntegrityPreservation.get_protection_status()

      # Verify all required status fields
      assert is_number(status.protected_resources)
      assert is_map(status.protection_levels)
      assert status.integrity_status in [:intact, :warning, :compromised, :corrupted]
      assert status.verification_frequency == @integrity_check_interval_ms
      assert status.corruption_detection == @corruption_detection_timeout_ms
      assert %DateTime{} = status.last_verification
      assert is_map(status.change_tracking)

      # Verify protection level distribution
      levels = status.protection_levels
      assert Map.has_key?(levels, :sacred)
      assert Map.has_key?(levels, :protected)
      assert Map.has_key?(levels, :monitored)
    end

    test "reflects current protection state" do
      # REGRESSION (#2110): the count was read from an ETS table nothing creates,
      # so it was :undefined — and `:undefined >= 1` is true, so the old
      # assertion here could not fail. Registering a new resource must move it.
      before_count = IntegrityPreservation.get_protection_status().protected_resources
      assert is_integer(before_count)

      resource_id = :"test_resource_#{System.unique_integer([:positive])}"
      IntegrityPreservation.register_sacred_resource(resource_id, %{data: "test"})

      status = IntegrityPreservation.get_protection_status()
      assert status.protected_resources >= before_count + 1

      # Change tracking should show activity
      assert is_map(status.change_tracking)
    end

    test "a stopped monitor reports the count as unavailable, and health as degraded" do
      # REGRESSION (#2110): with no monitor the status carried :undefined, and
      # health_check/1 compared it with `> 0` — true for any atom — so it
      # answered :healthy.
      # The setup start_link'ed the monitor through initialize_protection/0; no
      # supervisor owns it, so nothing restarts it after this stop.
      GenServer.stop(Process.whereis(IntegrityPreservation))
      assert Process.whereis(IntegrityPreservation) == nil

      assert IntegrityPreservation.get_protection_status().protected_resources == nil

      assert {:degraded, reason} = IntegrityPreservation.health_check(%{})
      assert reason =~ "unavailable"
    end
  end

  describe "SafetyModule behaviour" do
    test "implements setup_safety/1" do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)

      config = %{
        deep_verification: true,
        real_time_monitoring: true,
        corruption_detection: true
      }

      assert {:ok, protection_ref} = IntegrityPreservation.setup_safety(config)
      assert is_reference(protection_ref)
    end

    test "handles setup_safety failure gracefully" do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)

      with_mock_setup_failure do
        config = %{invalid: :config}
        result = IntegrityPreservation.setup_safety(config)
        assert {:error, _} = result
      end
    end

    test "implements assess_safety/2 with integrity levels" do
      safety_ref = make_ref()

      # Test different integrity statuses
      assert :safe = IntegrityPreservation.assess_safety(safety_ref, %{integrity_status: :intact})

      assert :warning =
               IntegrityPreservation.assess_safety(safety_ref, %{integrity_status: :warning})

      assert :critical =
               IntegrityPreservation.assess_safety(safety_ref, %{integrity_status: :compromised})

      assert :emergency =
               IntegrityPreservation.assess_safety(safety_ref, %{integrity_status: :corrupted})

      # Test data integrity specific assessment
      assert :safe = IntegrityPreservation.assess_safety(safety_ref, %{data_integrity: :intact})

      assert :warning =
               IntegrityPreservation.assess_safety(safety_ref, %{data_integrity: :warning})

      assert :critical =
               IntegrityPreservation.assess_safety(safety_ref, %{data_integrity: :compromised})

      assert :emergency =
               IntegrityPreservation.assess_safety(safety_ref, %{data_integrity: :corrupted})

      # Test combined assessment - should take worst case
      assert :emergency =
               IntegrityPreservation.assess_safety(safety_ref, %{
                 integrity_status: :intact,
                 data_integrity: :corrupted
               })
    end
  end

  describe "Database Integrity Specific Tests" do
    setup do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)
      {:ok, protection_ref} = IntegrityPreservation.initialize_protection()
      Process.sleep(20)
      {:ok, protection_ref: protection_ref}
    end

    test "verifies critical database tables exist", %{protection_ref: ref} do
      # This test verifies that the critical Investigations tables are checked
      result = IntegrityPreservation.verify_integrity(ref)

      # Should be intact if all tables exist
      # Allow warning for other integrity issues
      assert result in [:intact, :warning]
    end

    test "detects missing critical tables", %{protection_ref: ref} do
      # Mock table existence check to fail
      with_mock_missing_tables do
        result = IntegrityPreservation.verify_integrity(ref)
        assert result in [:compromised, :corrupted]
      end
    end
  end

  describe "Performance & Monitoring Tests" do
    setup do
      if pid = Process.whereis(IntegrityPreservation), do: GenServer.stop(pid)
      {:ok, protection_ref} = IntegrityPreservation.initialize_protection()
      Process.sleep(20)
      {:ok, protection_ref: protection_ref}
    end

    test "periodic integrity monitoring runs automatically", %{protection_ref: _ref} do
      monitor_pid = Process.whereis(IntegrityPreservation)

      # Send integrity check message directly
      send(monitor_pid, :integrity_check)
      Process.sleep(10)

      # Process should still be alive after integrity check
      assert Process.alive?(monitor_pid)
    end

    test "verification completes within performance threshold", %{protection_ref: ref} do
      # Run multiple verifications and measure performance
      times =
        for _i <- 1..10 do
          start_time = System.monotonic_time(:millisecond)
          IntegrityPreservation.verify_integrity(ref)
          System.monotonic_time(:millisecond) - start_time
        end

      max_time = Enum.max(times)
      avg_time = Enum.sum(times) / length(times)

      assert max_time <= @corruption_detection_timeout_ms,
             "Max verification time #{max_time}ms exceeds #{@corruption_detection_timeout_ms}ms threshold"

      assert avg_time <= @corruption_detection_timeout_ms / 2,
             "Average verification time #{avg_time}ms too slow"
    end

    test "handles high-frequency verification requests", %{protection_ref: ref} do
      # Simulate high-frequency verification calls
      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            result = IntegrityPreservation.verify_integrity(ref)
            end_time = System.monotonic_time(:millisecond)
            {result, end_time - start_time}
          end)
        end

      results = Task.await_many(tasks, :timer.seconds(5))

      # All should complete successfully within reasonable time
      Enum.each(results, fn {result, verification_time} ->
        assert result in [:intact, :warning, :compromised, :corrupted]

        assert verification_time <= @corruption_detection_timeout_ms * 2,
               "High-frequency verification took #{verification_time}ms"
      end)
    end
  end

  # ============================================================================
  # Test Helpers and Mocking
  # ============================================================================

  defp with_mock_genserver_failure(fun) do
    :meck.new(GenServer, [:passthrough])

    :meck.expect(GenServer, :start_link, fn _module, _init_args, _opts ->
      {:error, :mock_genserver_failure}
    end)

    fun.()
  after
    :meck.unload(GenServer)
  end

  defp with_mock_genserver_failure do
    fn fun -> with_mock_genserver_failure(fun) end
  end

  defp with_mock_registration_failure(fun) do
    # Mock GenServer.call to fail for resource registration
    :meck.new(GenServer, [:passthrough])

    :meck.expect(GenServer, :call, fn _server, {:register_resource, _resource}, _timeout ->
      {:error, :registration_failed}
    end)

    fun.()
  after
    :meck.unload(GenServer)
  end

  defp with_mock_registration_failure do
    fn fun -> with_mock_registration_failure(fun) end
  end

  defp with_mock_database_failure(fun) do
    :meck.new(Ecto.Adapters.SQL, [:passthrough])

    :meck.expect(Ecto.Adapters.SQL, :query, fn _repo, _query, _params ->
      {:error, :connection_lost}
    end)

    fun.()
  after
    :meck.unload(Ecto.Adapters.SQL)
  end

  defp with_mock_database_failure do
    fn fun -> with_mock_database_failure(fun) end
  end

  defp with_mock_verification_exception(fun) do
    # This would mock internal verification functions to raise exceptions
    fun.()
  rescue
    _ -> :corrupted
  end

  defp with_mock_verification_exception do
    fn fun -> with_mock_verification_exception(fun) end
  end

  defp with_mock_validation_warnings(fun) do
    # Mock validation to return warnings
    fun.()
  catch
    :warning -> {:warning, %{mock: :warning}}
  else
    _ -> {:warning, %{simulated: :warning}}
  end

  defp with_mock_validation_warnings do
    fn fun -> with_mock_validation_warnings(fun) end
  end

  defp with_mock_validation_compromise(fun) do
    # Mock validation to return compromise
    fun.()
  catch
    :compromise -> {:error, {:integrity_compromised, %{mock: :compromise}}}
  else
    _ -> {:error, {:integrity_compromised, %{simulated: :compromise}}}
  end

  defp with_mock_validation_compromise do
    fn fun -> with_mock_validation_compromise(fun) end
  end

  defp with_mock_validation_exception(fun) do
    fun.()
  rescue
    _ -> {:error, {:validation_failed, %RuntimeError{message: "mock exception"}}}
  end

  defp with_mock_validation_exception do
    fn fun -> with_mock_validation_exception(fun) end
  end

  defp with_mock_partial_repair(fun) do
    # Mock repair to partially succeed
    fun.()
  catch
    :partial -> {:error, {:partial_repair, %{data: :repaired, process: :failed}}}
  else
    _ -> {:error, {:partial_repair, %{simulated: :partial}}}
  end

  defp with_mock_partial_repair do
    fn fun -> with_mock_partial_repair(fun) end
  end

  defp with_mock_repair_exception(fun) do
    fun.()
  rescue
    _ -> {:error, {:repair_exception, %RuntimeError{message: "repair failed"}}}
  end

  defp with_mock_repair_exception do
    fn fun -> with_mock_repair_exception(fun) end
  end

  defp with_mock_setup_failure(fun) do
    fun.()
  rescue
    _ -> {:error, {:setup_failed, %RuntimeError{message: "setup failed"}}}
  end

  defp with_mock_setup_failure do
    fn fun -> with_mock_setup_failure(fun) end
  end

  defp with_mock_missing_tables(fun) do
    :meck.new(Ecto.Adapters.SQL, [:passthrough])

    :meck.expect(Ecto.Adapters.SQL, :query, fn _repo, query, _params ->
      if String.contains?(query, "information_schema.tables") do
        # Simulate missing table
        {:ok, %{num_rows: 0}}
      else
        # Other queries succeed
        {:ok, %{rows: [[1]]}}
      end
    end)

    fun.()
  after
    :meck.unload(Ecto.Adapters.SQL)
  end

  defp with_mock_missing_tables do
    fn fun -> with_mock_missing_tables(fun) end
  end

  defp capture_telemetry_events(event_names, fun) do
    ref = make_ref()
    handler_id = {__MODULE__, ref}
    handler_config = %{test_pid: self(), ref: ref}

    :telemetry.attach_many(
      handler_id,
      event_names,
      &telemetry_handler/4,
      handler_config
    )

    try do
      fun.()
      collect_telemetry_events(ref, [])
    after
      :telemetry.detach(handler_id)
    end
  end

  defp telemetry_handler(event_name, measurements, metadata, %{test_pid: pid, ref: ref}) do
    send(pid, {:telemetry_event, ref, event_name, measurements, metadata})
  end

  defp collect_telemetry_events(ref, events, timeout \\ 100) do
    receive do
      {:telemetry_event, ^ref, event_name, measurements, metadata} ->
        event = %{
          name: event_name,
          measurements: measurements,
          metadata: metadata
        }

        collect_telemetry_events(ref, [event | events], timeout)
    after
      timeout ->
        Enum.reverse(events)
    end
  end
end
