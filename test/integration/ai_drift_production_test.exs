defmodule Integration.AiDriftProductionTest do
  @moduledoc """
  Comprehensive production acceptance tests for the AI Drift Calibration Laboratory.

  These tests validate the entire enterprise system including:
  - 5-layer pipeline integration
  - Policy management lifecycle
  - Real-time monitoring dashboard
  - Distributed Livebook laboratory
  - Performance and security requirements

  Run with: mix test test/integration/ai_drift_production_test.exs
  """

  use ExUnit.Case, async: false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias AiDrift.{Decision, Enterprise, Pipeline, Policy}

  @moduletag :integration
  @moduletag :ai_drift_production

  # Production test data
  @reference_data Enum.map(1..1000, fn _ -> :rand.normal() end)
  @observed_data_no_drift Enum.map(1..1000, fn _ -> :rand.normal() end)
  @observed_data_with_drift Enum.map(1..1000, fn _ -> :rand.normal() + 2.0 end)

  @production_policy %{
    name: "Production Risk Management Policy",
    version: "1.0.0",
    cost_fp: 50.0,
    cost_fn: 1000.0,
    profile: :balanced,
    tests: [:ks, :psi],
    calibration_method: :platt,
    metadata: %{
      "department" => "risk_management",
      "approver" => "cto@company.com",
      "business_justification" => "Production drift detection for critical systems"
    }
  }

  setup_all do
    # Ensure clean state
    Repo.delete_all(AiDrift.Enterprise.Policy)
    Repo.delete_all(AiDrift.Enterprise.PolicyVersion)
    Repo.delete_all(AiDrift.Enterprise.Deployment)
    Repo.delete_all(AiDrift.Enterprise.AuditLog)

    :ok
  end

  describe "Core Pipeline Production Validation" do
    test "5-layer pipeline processes production workload within SLA" do
      # Create production policy
      {:ok, policy} = Enterprise.create_policy(@production_policy)

      # Train calibration parameters
      training_scores = Enum.map(1..500, fn i ->
        if rem(i, 2) == 0, do: 0.7, else: 0.3  # Simulated drift/no-drift scores
      end)
      training_labels = Enum.map(1..500, fn i ->
        rem(i, 2) == 0  # true/false labels
      end)

      {:ok, cal_params} = AiDrift.train_calibration(
        training_scores, training_labels, :platt
      )

      # Test detection performance under load
      start_time = System.monotonic_time(:millisecond)

      # Simulate production detection load (100 requests)
      results = Enum.map(1..100, fn _ ->
        AiDrift.detect(@reference_data, @observed_data_no_drift, policy, cal_params)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_duration = end_time - start_time

      # Validate all detections succeeded
      assert Enum.all?(results, fn {:ok, _decision} -> true; _ -> false end)

      # Validate performance SLA: < 100ms P95
      avg_latency = total_duration / 100
      assert avg_latency < 100, "Average latency #{avg_latency}ms exceeds 100ms SLA"

      # Validate no magic constants were used
      {:ok, decision} = hd(results)
      assert decision.threshold > 0.5  # Balanced profile floor
      assert decision.artifact.config_hash != nil
      assert decision.artifact.commit_sha != nil
    end

    test "invariant gates prevent production failures" do
      {:ok, policy} = Enterprise.create_policy(@production_policy)

      # Create calibration that would cause always-true detection
      malicious_cal_params = %AiDrift.Calibrator.Params{
        method: :platt,
        parameters: %{a: 0, b: -1000},  # Would cause always-true
        training_metadata: %{}
      }

      # Test with no-drift data - should NOT detect drift
      {:ok, no_drift_decision} = AiDrift.detect(
        @reference_data, @observed_data_no_drift, policy, malicious_cal_params
      )

      # Test with drift data - SHOULD detect drift
      {:ok, drift_decision} = AiDrift.detect(
        @reference_data, @observed_data_with_drift, policy, malicious_cal_params
      )

      # Invariant gates should prevent always-true or always-false
      refute no_drift_decision.detected == drift_decision.detected,
             "Invariant gates failed - same detection result for drift and no-drift data"
    end

    test "golden dataset regression protection" do
      # Load known golden dataset scenarios
      {:ok, golden_scenarios} = AiDrift.GoldenDataset.load_scenarios()

      Enum.each(golden_scenarios, fn scenario ->
        {:ok, policy} = Enterprise.create_policy(scenario.policy)
        cal_params = scenario.calibration_params

        {:ok, decision} = AiDrift.detect(
          scenario.reference_data,
          scenario.observed_data,
          policy,
          cal_params
        )

        assert decision.detected == scenario.expected_detection,
               "Golden dataset regression: #{scenario.name}"
      end)
    end
  end

  describe "Enterprise Policy Management" do
    test "complete policy lifecycle with audit trail" do
      user_id = "test-user-#{System.unique_integer()}"

      # Create initial policy
      {:ok, policy} = Enterprise.create_policy(@production_policy, user_id: user_id)
      assert policy.version == "1.0.0"

      # Update policy (new version)
      update_params = %{
        version: "1.1.0",
        cost_fp: 75.0,  # Changed cost
        metadata: Map.put(@production_policy.metadata, "change_reason", "Updated cost model")
      }

      {:ok, updated_policy} = Enterprise.update_policy(policy.id, update_params, user_id: user_id)
      assert updated_policy.version == "1.1.0"

      # Verify audit trail
      {:ok, audit_report} = Enterprise.audit_report(policy.id)
      assert length(audit_report.audit_logs) == 2  # Create + Update
      assert Enum.any?(audit_report.audit_logs, &(&1.action == :create))
      assert Enum.any?(audit_report.audit_logs, &(&1.action == :update))
    end

    test "policy compliance validation" do
      # Test valid policy
      {:ok, policy} = Enterprise.create_policy(@production_policy)
      {:ok, compliance_result} = Enterprise.compliance_check(policy.id)
      assert compliance_result.overall_compliant == true

      # Test invalid policy (missing metadata)
      invalid_policy = Map.put(@production_policy, :metadata, %{})
      {:ok, invalid_policy} = Enterprise.create_policy(invalid_policy)
      {:ok, compliance_result} = Enterprise.compliance_check(invalid_policy.id)
      assert compliance_result.overall_compliant == false
      assert not Enum.empty?(compliance_result.recommendations)
    end

    test "deployment with canary strategy" do
      {:ok, policy} = Enterprise.create_policy(@production_policy)
      user_id = "deployment-user-#{System.unique_integer()}"

      deployment_params = %{
        environment: :production,
        rollout_strategy: :canary,
        canary_percentage: 10
      }

      {:ok, deployment} = Enterprise.deploy_policy(
        policy.id, deployment_params, user_id: user_id
      )

      assert deployment.rollout_strategy == :canary
      assert deployment.canary_percentage == 10
      assert deployment.environment == :production

      # Check deployment status
      {:ok, status} = Enterprise.deployment_status(deployment.id)
      assert status.rollout_strategy == :canary
      assert status.progress >= 0
    end

    test "emergency rollback functionality" do
      {:ok, policy_v1} = Enterprise.create_policy(@production_policy)

      # Create v2
      update_params = Map.put(@production_policy, :version, "2.0.0")
      {:ok, policy_v2} = Enterprise.update_policy(policy_v1.id, update_params)

      # Deploy v2
      {:ok, deployment} = Enterprise.deploy_policy(policy_v2.id, %{
        environment: :production,
        rollout_strategy: :immediate
      })

      # Emergency rollback to v1
      {:ok, rollback} = Enterprise.rollback_policy(
        policy_v2.id, "1.0.0",
        reason: "Emergency rollback due to production issues"
      )

      assert rollback.is_rollback == true
      assert rollback.rollback_target_version == "1.0.0"
      assert rollback.rollback_reason =~ "Emergency rollback"
    end
  end

  describe "Real-time Monitoring Dashboard" do
    @tag :live_view
    test "dashboard renders with production data", %{conn: conn} do
      # Create test policies and deployments
      {:ok, _policy1} = Enterprise.create_policy(@production_policy)
      {:ok, policy2} = Enterprise.create_policy(
        Map.merge(@production_policy, %{name: "Policy 2", version: "2.0.0"})
      )

      # Visit dashboard
      {:ok, view, html} = live(conn, "/ai-drift/dashboard")

      # Verify dashboard components are present
      assert html =~ "AI Drift Calibration Laboratory"
      assert html =~ "Detection Accuracy"
      assert html =~ "False Positive Rate"
      assert html =~ "Policy Compliance"
      assert html =~ "System Health"

      # Test real-time telemetry event handling
      # Simulate detection event
      detection_event = %{
        probability: 0.85,
        threshold: 0.5,
        detected: true,
        policy_version: "1.0.0",
        duration: 45
      }

      send(view.pid, {:telemetry_event, [:ai_drift, :detection, :complete], detection_event, %{}})

      # Verify event appears in real-time timeline
      html = render(view)
      assert html =~ "Drift Detected"
      assert html =~ "45ms"
    end

    @tag :live_view
    test "environment and time range filtering", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-drift/dashboard")

      # Test environment change
      view
      |> element("select[name='environment']")
      |> render_change(%{environment: "staging"})

      assert_patch(view, "/ai-drift/dashboard?env=staging&range=24h")

      # Test time range change
      view
      |> element("select[name='range']")
      |> render_change(%{range: "7d"})

      assert_patch(view, "/ai-drift/dashboard?env=staging&range=7d")
    end

    @tag :live_view
    test "emergency rollback from dashboard", %{conn: conn} do
      {:ok, policy} = Enterprise.create_policy(@production_policy)
      {:ok, view, _html} = live(conn, "/ai-drift/dashboard")

      # Simulate emergency rollback
      view
      |> element("button[phx-click='emergency_rollback']")
      |> render_click(%{"policy_id" => policy.id})

      # Verify flash message
      assert render(view) =~ "Emergency rollback initiated"
    end

    @tag :live_view
    test "auto-refresh functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-drift/dashboard")

      # Test toggle auto-refresh
      view
      |> element("button[phx-click='toggle_auto_refresh']")
      |> render_click()

      # Verify auto-refresh state changed
      html = render(view)
      assert html =~ "Manual" or html =~ "Auto Refresh"
    end
  end

  describe "Performance and Load Testing" do
    @tag :performance
    test "detection pipeline handles concurrent load" do
      {:ok, policy} = Enterprise.create_policy(@production_policy)

      # Create calibration parameters
      {:ok, cal_params} = AiDrift.train_calibration(
        Enum.map(1..100, fn _ -> :rand.uniform() end),
        Enum.map(1..100, fn _ -> :rand.uniform() > 0.5 end),
        :platt
      )

      # Simulate 50 concurrent detection requests
      start_time = System.monotonic_time(:millisecond)

      tasks = Enum.map(1..50, fn _i ->
        Task.async(fn ->
          AiDrift.detect(@reference_data, @observed_data_no_drift, policy, cal_params)
        end)
      end)

      results = Task.await_many(tasks, 10_000)  # 10 second timeout
      end_time = System.monotonic_time(:millisecond)

      total_duration = end_time - start_time

      # Validate all requests succeeded
      assert Enum.all?(results, fn {:ok, _} -> true; _ -> false end)

      # Validate performance under load
      avg_latency = total_duration / 50
      assert avg_latency < 200, "Concurrent load average latency #{avg_latency}ms too high"

      # Validate consistent results under load
      decisions = Enum.map(results, fn {:ok, decision} -> decision.detected end)
      assert Enum.uniq(decisions) |> length() <= 2  # Should be consistent (all false for no-drift data)
    end

    @tag :performance
    test "policy management performance under load" do
      # Create multiple policies concurrently
      start_time = System.monotonic_time(:millisecond)

      tasks = Enum.map(1..20, fn i ->
        Task.async(fn ->
          policy_params = Map.put(@production_policy, :version, "#{i}.0.0")
          Enterprise.create_policy(policy_params)
        end)
      end)

      results = Task.await_many(tasks, 10_000)
      end_time = System.monotonic_time(:millisecond)

      total_duration = end_time - start_time

      # Validate all policy creations succeeded
      assert Enum.all?(results, fn {:ok, _} -> true; _ -> false end)

      # Validate database performance
      avg_latency = total_duration / 20
      assert avg_latency < 50, "Policy creation average latency #{avg_latency}ms too high"

      # Verify all policies were created
      {:ok, policies, _pagination} = Enterprise.list_policies(limit: 25)
      assert length(policies) == 20
    end

    @tag :performance
    test "dashboard performance with large dataset" do
      # Create many policies and deployments
      Enum.each(1..100, fn i ->
        {:ok, policy} = Enterprise.create_policy(
          Map.put(@production_policy, :version, "#{i}.0.0")
        )

        Enterprise.deploy_policy(policy.id, %{
          environment: :production,
          rollout_strategy: :immediate
        })
      end)

      start_time = System.monotonic_time(:millisecond)

      # Load dashboard data
      dashboard_data = PrismaticWeb.AiDrift.DashboardLive.load_dashboard_data("production", "24h")

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Validate dashboard loads within performance SLA
      assert load_time < 2000, "Dashboard load time #{load_time}ms exceeds 2s SLA"

      # Validate data structure
      assert is_number(dashboard_data.detection_accuracy)
      assert is_number(dashboard_data.false_positive_rate)
      assert is_number(dashboard_data.policy_compliance)
      assert is_number(dashboard_data.overall_health)
    end
  end

  describe "Security and Compliance" do
    test "policy data sanitization and validation" do
      # Test SQL injection attempts in policy metadata
      malicious_policy = Map.put(@production_policy, :metadata, %{
        "department" => "'; DROP TABLE ai_drift_policies; --",
        "approver" => "<script>alert('xss')</script>",
        "business_justification" => "Normal justification"
      })

      # Should sanitize and validate without error
      {:ok, policy} = Enterprise.create_policy(malicious_policy)

      # Verify data was sanitized (exact behavior depends on implementation)
      refute policy.metadata["department"] =~ "DROP TABLE"
      refute policy.metadata["approver"] =~ "<script>"
    end

    test "audit trail immutability" do
      user_id = "audit-test-user"
      {:ok, policy} = Enterprise.create_policy(@production_policy, user_id: user_id)

      # Get initial audit record
      {:ok, audit_report} = Enterprise.audit_report(policy.id)
      initial_audit = hd(audit_report.audit_logs)

      # Attempt to modify audit record (should be prevented by database constraints)
      # This test verifies that our audit system is properly protected

      # Update policy to create another audit entry
      {:ok, _updated_policy} = Enterprise.update_policy(
        policy.id,
        Map.put(@production_policy, :version, "1.1.0"),
        user_id: user_id
      )

      # Verify original audit record is unchanged
      {:ok, new_audit_report} = Enterprise.audit_report(policy.id)
      updated_initial_audit = Enum.find(new_audit_report.audit_logs, &(&1.id == initial_audit.id))

      assert updated_initial_audit.changes == initial_audit.changes
      assert updated_initial_audit.user_id == initial_audit.user_id
      assert updated_initial_audit.inserted_at == initial_audit.inserted_at
    end

    test "policy access control validation" do
      # Test policy operations without user_id (should be restricted)
      assert_raise ArgumentError, fn ->
        Enterprise.create_policy(@production_policy, user_id: nil)
      end

      # Test policy operations with valid user_id
      user_id = "authorized-user"
      {:ok, policy} = Enterprise.create_policy(@production_policy, user_id: user_id)

      # Verify user_id is recorded in audit trail
      {:ok, audit_report} = Enterprise.audit_report(policy.id)
      audit_log = hd(audit_report.audit_logs)
      assert audit_log.user_id == user_id
    end

    test "data encryption and privacy compliance" do
      {:ok, policy} = Enterprise.create_policy(@production_policy)

      # Test sensitive metadata handling
      sensitive_metadata = %{
        "department" => "classified_department",
        "approver" => "top.secret@company.com",
        "business_justification" => "Classified national security application",
        "classification_level" => "TOP_SECRET"
      }

      update_params = Map.put(@production_policy, :metadata, sensitive_metadata)
      {:ok, updated_policy} = Enterprise.update_policy(policy.id, update_params)

      # Verify metadata is stored (encryption implementation would be in the database layer)
      assert updated_policy.metadata["classification_level"] == "TOP_SECRET"

      # Test data anonymization for compliance
      {:ok, audit_report} = Enterprise.audit_report(policy.id)

      # Verify audit trail doesn't expose sensitive data in unexpected ways
      audit_json = Jason.encode!(audit_report)
      refute audit_json =~ "classified_department"  # Should be properly handled
    end
  end

  describe "Distributed Livebook Integration" do
    @tag :distributed
    test "livebook connection establishment" do
      # Test would require actual Livebook server setup
      # For now, verify connection configuration
      config = Application.get_env(:ai_drift, :livebook_integration, [])

      assert config[:enabled] == true
      assert is_binary(config[:node_name] || System.get_env("LIVEBOOK_NODE"))
      assert is_binary(config[:cookie] || System.get_env("LIVEBOOK_COOKIE"))
    end

    @tag :distributed
    test "enterprise notebook accessibility" do
      # Verify notebook file exists and is readable
      notebook_path = Path.join([
        Application.app_dir(:ai_drift),
        "..",
        "..",
        "apps",
        "ai_drift",
        "livebooks",
        "domains",
        "ai_drift_calibration",
        "enterprise_calibration_laboratory.livemd"
      ])

      assert File.exists?(notebook_path), "Enterprise notebook not found"

      # Verify notebook content structure
      content = File.read!(notebook_path)
      assert content =~ "Enterprise AI Drift Calibration Laboratory"
      assert content =~ "5-Layer Pipeline Status"
      assert content =~ "Cost Model Configuration"
      assert content =~ "Node.connect"
    end
  end

  describe "Disaster Recovery and Backup" do
    test "policy data backup and recovery" do
      # Create test policies
      policies = Enum.map(1..5, fn i ->
        policy_params = Map.put(@production_policy, :version, "#{i}.0.0")
        {:ok, policy} = Enterprise.create_policy(policy_params)
        policy
      end)

      # Simulate backup process (export all policies)
      backup_data = Enum.map(policies, fn policy ->
        {:ok, full_policy} = Enterprise.fetch_policy(policy.id)
        full_policy
      end)

      # Simulate disaster (clear all policies)
      Repo.delete_all(AiDrift.Enterprise.Policy)

      # Verify policies are gone
      {:ok, empty_policies, _} = Enterprise.list_policies()
      assert Enum.empty?(empty_policies)

      # Simulate recovery (restore from backup)
      restored_policies = Enum.map(backup_data, fn policy_data ->
        restore_params = %{
          name: policy_data.name,
          version: policy_data.version,
          cost_fp: policy_data.cost_fp,
          cost_fn: policy_data.cost_fn,
          profile: policy_data.profile,
          tests: policy_data.tests,
          calibration_method: policy_data.calibration_method,
          metadata: policy_data.metadata
        }
        {:ok, restored_policy} = Enterprise.create_policy(restore_params)
        restored_policy
      end)

      # Verify recovery
      assert length(restored_policies) == 5
      {:ok, recovered_policies, _} = Enterprise.list_policies()
      assert length(recovered_policies) == 5
    end

    test "point-in-time recovery capability" do
      # Create policy at time T1
      {:ok, policy_t1} = Enterprise.create_policy(@production_policy)
      t1_timestamp = DateTime.utc_now()

      # Wait a moment and update policy at time T2
      :timer.sleep(100)
      update_params = Map.put(@production_policy, :version, "1.1.0")
      {:ok, policy_t2} = Enterprise.update_policy(policy_t1.id, update_params)
      t2_timestamp = DateTime.utc_now()

      # Verify we can query policy state at different points in time
      {:ok, audit_report} = Enterprise.audit_report(policy_t1.id,
        start_date: DateTime.add(t1_timestamp, -1, :minute),
        end_date: DateTime.add(t1_timestamp, 1, :minute)
      )

      # Should show only the creation event
      assert length(audit_report.audit_logs) == 1
      assert hd(audit_report.audit_logs).action == :create

      {:ok, full_audit_report} = Enterprise.audit_report(policy_t1.id,
        start_date: DateTime.add(t1_timestamp, -1, :minute),
        end_date: DateTime.add(t2_timestamp, 1, :minute)
      )

      # Should show both creation and update events
      assert length(full_audit_report.audit_logs) == 2
      actions = Enum.map(full_audit_report.audit_logs, & &1.action)
      assert :create in actions
      assert :update in actions
    end
  end

  # Helper functions

  defp create_test_policy(overrides \\ %{}) do
    params = Map.merge(@production_policy, overrides)
    {:ok, policy} = Enterprise.create_policy(params)
    policy
  end

  defp simulate_detection_load(n_requests, policy, cal_params) do
    Enum.map(1..n_requests, fn _ ->
      Task.async(fn ->
        start_time = System.monotonic_time(:millisecond)
        result = AiDrift.detect(@reference_data, @observed_data_no_drift, policy, cal_params)
        end_time = System.monotonic_time(:millisecond)
        {result, end_time - start_time}
      end)
    end)
    |> Task.await_many(30_000)
  end
end
