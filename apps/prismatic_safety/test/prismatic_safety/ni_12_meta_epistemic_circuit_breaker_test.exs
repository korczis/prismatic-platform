defmodule NI12MetaEpistemicCircuitBreakerTest.NoOpContact do
  @moduledoc """
  Support module for NI12MetaEpistemicCircuitBreakerTest.

  Deliberately implements NEITHER `epistemic_emergency_notification/1` NOR
  `emergency_notification/1` so calls against it from
  `PrismaticSafety.NI12MetaEpistemicCircuitBreaker` raise `UndefinedFunctionError`,
  exercising the `rescue error in [UndefinedFunctionError]` clauses in
  `notify_emergency_contacts/3` and `send_emergency_notifications/2`.
  """
end

defmodule PrismaticSafety.NI12MetaEpistemicCircuitBreakerTest do
  use ExUnit.Case, async: false

  alias NI12MetaEpistemicCircuitBreakerTest.NoOpContact
  alias PrismaticSafety.NI12MetaEpistemicCircuitBreaker, as: NI12

  # NI12 always calls `GenServer.call(__MODULE__, ...)` against the module's
  # own default registered name, so only one instance may run at a time.
  # Each test starts a fresh, uniquely-configured instance via
  # `start_supervised!/1` (auto-stopped at test end) and `async: false` keeps
  # tests from racing for the same registered name.

  describe "get_system_status/0" do
    test "returns a complete, well-formed status map" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert {:ok, status} = NI12.get_system_status()
      assert status.circuit_status == :active
      assert is_map(status.layer_health)
      assert is_integer(status.active_threats)
      assert is_integer(status.interventions_last_24h)
      assert is_float(status.detection_accuracy) or is_integer(status.detection_accuracy)
      assert is_map(status.performance_stats)
      assert is_map(status.configuration)
      assert status.configuration.detection_sensitivity == 0.75
    end
  end

  describe "scan_meta_threats/3" do
    test "detects deterministic cross-layer correlations from the built-in demo signals" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert {:ok, scan_results} = NI12.scan_meta_threats(:comprehensive)

      assert is_integer(scan_results.threats_detected)
      assert is_integer(scan_results.cross_layer_correlations)
      assert is_boolean(scan_results.intervention_required)
      assert is_list(scan_results.threats)
      assert %DateTime{} = scan_results.timestamp

      # The fixed L1 (authority/rule) + L2 (dependency/behavioral) demo
      # signals correlate deterministically, so at least one meta-threat
      # is always produced.
      assert scan_results.threats_detected >= 1
      assert scan_results.cross_layer_correlations >= 1

      [threat | _] = scan_results.threats
      assert threat.threat_level in 1..10

      assert threat.recommended_protocol in [
               :awareness,
               :containment,
               :intervention,
               :emergency_shutdown
             ]

      assert is_binary(threat.id)
    end

    test "accepts an explicit layer_focus and user_context without error" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert {:ok, scan_results} =
               NI12.scan_meta_threats(:surface, [:l1_logic], %{vulnerability_score: 0.9})

      assert is_list(scan_results.threats)
    end
  end

  describe "execute_intervention/3 (happy path)" do
    test "authorizes and executes a low-severity :awareness protocol" do
      start_supervised!({NI12, [auto_monitor: false]})

      threat = %{
        id: "manual_threat_awareness",
        threat_level: 1,
        recommended_protocol: :awareness,
        affected_layers: [:l1_logic],
        threat_type: :authority_drift
      }

      assert {:ok, result} = NI12.execute_intervention(threat)
      assert result.protocol == :awareness
      assert result.threat_id == "manual_threat_awareness"
      assert result.user_notified == true
      assert result.restoration_eta == "immediate"
      assert is_binary(result.intervention_id)
    end

    test "rejects an unconsented, sub-threshold :emergency_shutdown request" do
      start_supervised!({NI12, [auto_monitor: false]})

      threat = %{
        id: "manual_threat_no_consent",
        threat_level: 5,
        recommended_protocol: :emergency_shutdown,
        affected_layers: [:l1_logic, :l2_neural]
      }

      assert {:error, {:authorization_failed, :emergency_requires_consent}} =
               NI12.execute_intervention(threat)
    end

    test "authorizes :emergency_shutdown at threat_level 10 without explicit consent" do
      start_supervised!({NI12, [auto_monitor: false]})

      threat = %{
        id: "manual_threat_max_level",
        threat_level: 10,
        recommended_protocol: :emergency_shutdown,
        affected_layers: [:l1_logic, :l2_neural, :l3_linguistic]
      }

      assert {:ok, result} = NI12.execute_intervention(threat)
      assert result.protocol == :emergency_shutdown
      assert result.restoration_eta == "manual restoration required"
    end
  end

  describe "execute_intervention/3 with a full scan-derived threat (integration)" do
    test "runs the full scan -> intervention -> forensic report pipeline" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert {:ok, %{threats: [threat | _]}} = NI12.scan_meta_threats(:comprehensive)

      assert {:ok, intervention_result} = NI12.execute_intervention(threat, nil, true)
      assert intervention_result.threat_id == threat.id

      assert intervention_result.protocol in [
               :awareness,
               :containment,
               :intervention,
               :emergency_shutdown
             ]

      assert {:ok, forensic_report} = NI12.generate_forensic_report(threat.id)
      assert forensic_report.incident_id == threat.id
      assert forensic_report.incident_summary.threat_level == threat.threat_level
      assert is_list(forensic_report.recommendations)
      assert forensic_report.recommendations != []
    end
  end

  describe "generate_forensic_report/3" do
    test "returns an error for an unknown incident id" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert {:error, :incident_not_found} =
               NI12.generate_forensic_report("no_such_incident_id")
    end

    test "omits recommendations when include_recommendations is false" do
      start_supervised!({NI12, [auto_monitor: false]})

      {:ok, %{threats: [threat | _]}} = NI12.scan_meta_threats(:comprehensive)

      assert {:ok, report} =
               NI12.generate_forensic_report(threat.id, :comprehensive, false)

      assert report.recommendations == []
    end
  end

  describe "emergency_shutdown/3" do
    test "rejects an invalid override code" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert {:error, :unauthorized} =
               NI12.emergency_shutdown("test emergency", "ops@example.com", "WRONG_CODE")
    end

    test "activates shutdown and safely swallows UndefinedFunctionError from a misbehaving emergency contact" do
      start_supervised!({NI12, [emergency_contacts: [NoOpContact], auto_monitor: false]})

      assert :ok =
               NI12.emergency_shutdown(
                 "regression test emergency",
                 "ops@example.com",
                 "EMERGENCY_OVERRIDE_2025"
               )

      # The GenServer must still be alive and responsive: the
      # UndefinedFunctionError raised inside notify_emergency_contacts/3 must
      # never crash the circuit breaker process.
      assert {:ok, status} = NI12.get_system_status()
      assert status.circuit_status == :shutdown
    end

    test "swallows UndefinedFunctionError from a misbehaving contact during an emergency_shutdown intervention protocol" do
      start_supervised!({NI12, [emergency_contacts: [NoOpContact], auto_monitor: false]})

      threat = %{
        id: "manual_threat_emergency_contacts",
        threat_level: 10,
        recommended_protocol: :emergency_shutdown,
        affected_layers: [:l1_logic, :l2_neural, :l3_linguistic]
      }

      # send_emergency_notifications/2 calls
      # NoOpContact.epistemic_emergency_notification/1, which does not exist;
      # the call must be rescued and the intervention must still succeed.
      assert {:ok, result} = NI12.execute_intervention(threat)
      assert result.protocol == :emergency_shutdown

      assert {:ok, _status} = NI12.get_system_status()
    end
  end

  describe "configure_circuit/2" do
    test "accepts valid configuration updates" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert :ok = NI12.configure_circuit(%{detection_sensitivity: 0.9, learning_rate: 0.2})

      assert {:ok, status} = NI12.get_system_status()
      assert status.configuration.detection_sensitivity == 0.9
      assert status.configuration.learning_rate == 0.2
    end

    test "rejects out-of-range configuration values" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert {:error, {:validation_failed, errors}} =
               NI12.configure_circuit(%{detection_sensitivity: 5.0})

      assert is_list(errors)
      assert errors != []
    end
  end

  describe "subscribe_threat_alerts/2" do
    test "subscribes the calling process by default" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert :ok = NI12.subscribe_threat_alerts()
    end

    test "subscribes an explicit pid with explicit alert types" do
      start_supervised!({NI12, [auto_monitor: false]})

      assert :ok = NI12.subscribe_threat_alerts(self(), [:emergency_shutdown])
    end
  end

  describe "malformed-state resilience (BadMapError/KeyError rescue in execute_meta_threat_scan/4)" do
    test "scan_meta_threats/3 returns a scan_exception error instead of crashing when circuit_state is corrupted" do
      {:ok, pid} = start_supervised({NI12, [auto_monitor: false]})
      :sys.replace_state(pid, fn state -> %{state | circuit_state: :not_a_map} end)

      assert {:error, {:scan_exception, %BadMapError{}}} = NI12.scan_meta_threats(:surface)
      assert Process.alive?(pid)

      # The genserver keeps serving requests after the rescued exception.
      assert {:ok, _status} = NI12.get_system_status()
    end
  end

  describe "malformed-state resilience (BadMapError/KeyError rescue in execute_threat_intervention/4)" do
    test "execute_intervention/3 returns an intervention_exception error instead of crashing when circuit_state is corrupted" do
      {:ok, pid} = start_supervised({NI12, [auto_monitor: false]})
      :sys.replace_state(pid, fn state -> %{state | circuit_state: :not_a_map} end)

      threat = %{
        id: "manual_threat_corrupted_state",
        threat_level: 1,
        recommended_protocol: :awareness,
        affected_layers: [:l1_logic]
      }

      assert {:error, {:intervention_exception, %BadMapError{}}} =
               NI12.execute_intervention(threat)

      assert Process.alive?(pid)
    end
  end
end
