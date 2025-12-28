# Test Helper for Mycelial Quality Organism (MQO) Tests
# Provides common setup, mocks, and utilities for all MQO test suites

ExUnit.start(capture_log: true)

defmodule MQO.TestHelpers do
  @moduledoc """
  Common test helpers, fixtures, and mocks for MQO verification tests.
  """

  @test_quality_dir "/tmp/mqo_test_quality"
  @test_evidence_dir "/tmp/mqo_test_evidence"

  # ============================================================================
  # SETUP HELPERS
  # ============================================================================

  def setup_test_quality_directory do
    cleanup_test_directories()
    File.mkdir_p!(@test_quality_dir)
    File.mkdir_p!(Path.join(@test_quality_dir, "evidence"))
    File.mkdir_p!(Path.join(@test_quality_dir, "incidents"))
    File.mkdir_p!(Path.join(@test_quality_dir, "lockdowns"))
    @test_quality_dir
  end

  def cleanup_test_directories do
    if File.exists?(@test_quality_dir), do: File.rm_rf!(@test_quality_dir)
    if File.exists?(@test_evidence_dir), do: File.rm_rf!(@test_evidence_dir)
  end

  def test_quality_dir, do: @test_quality_dir
  def test_evidence_dir, do: @test_evidence_dir

  # ============================================================================
  # CONTRACT FIXTURES
  # ============================================================================

  def create_test_contract(quality_dir, opts \\ []) do
    version = Keyword.get(opts, :version, "1.0.0")

    contract_content = """
    version: "#{version}"
    name: "test-quality-contract"

    gates:
      compile:
        enabled: true
        thresholds:
          errors: 0
          warnings: 0
        time_budget_ms: 120000

      dialyzer:
        enabled: true
        thresholds:
          violations: 0
        time_budget_ms: 300000

      credo_strict:
        enabled: true
        thresholds:
          violations: 0
        time_budget_ms: 60000

      format:
        enabled: true
        thresholds:
          files_formatted: 100
        time_budget_ms: 30000

      test_quality:
        enabled: true
        thresholds:
          coverage_percent: 80
        time_budget_ms: 180000

    enforcement:
      mode: strict
      lockdown_enabled: true
      bypass_detection: true
      tamper_protection: true

    thresholds:
      lockdown:
        consecutive_failures: 3
        tamper_attempts: 1
        bypass_attempts: 2
    """

    contract_path = Path.join(quality_dir, "contract.yml")
    File.write!(contract_path, contract_content)

    # Create contract digest
    digest = :crypto.hash(:sha256, contract_content) |> Base.encode16(case: :lower)
    digest_path = Path.join(quality_dir, "contract.sha256")
    File.write!(digest_path, "#{digest}  contract.yml\n")

    contract_path
  end

  def create_tampered_contract(quality_dir) do
    # Create a valid contract first
    contract_path = create_test_contract(quality_dir)

    # Then modify it without updating digest
    modified_content = File.read!(contract_path) <> "\n# Tampered\n"
    File.write!(contract_path, modified_content)

    contract_path
  end

  # ============================================================================
  # EVIDENCE FIXTURES
  # ============================================================================

  def create_test_evidence_bundle(evidence_dir, opts \\ []) do
    run_id = Keyword.get(opts, :run_id, "test-#{:os.system_time(:millisecond)}")
    passed = Keyword.get(opts, :passed, true)

    bundle_dir = Path.join(evidence_dir, "history/#{run_id}")
    File.mkdir_p!(bundle_dir)
    File.mkdir_p!(Path.join(bundle_dir, "incidents"))

    # Create report.json
    report = %{
      run_id: run_id,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      summary: %{
        total_gates: 5,
        passed: if(passed, do: 5, else: 3),
        failed: if(passed, do: 0, else: 2),
        success_rate: if(passed, do: 1.0, else: 0.6)
      },
      gates: [],
      incidents: []
    }
    report_path = Path.join(bundle_dir, "report.json")
    File.write!(report_path, Jason.encode!(report, pretty: true))

    # Create report.md
    report_md_path = Path.join(bundle_dir, "report.md")
    File.write!(report_md_path, "# Test Evidence Report\n\nRun ID: #{run_id}\n")

    # Create env.json
    env = %{
      elixir_version: System.version(),
      otp_release: :erlang.system_info(:otp_release) |> List.to_string(),
      mix_env: "test",
      hostname: "test-host",
      user: "test-user"
    }
    env_path = Path.join(bundle_dir, "env.json")
    File.write!(env_path, Jason.encode!(env, pretty: true))

    # Create contract.sha256
    contract_digest_path = Path.join(bundle_dir, "contract.sha256")
    File.write!(contract_digest_path, "abc123def456  contract.yml\n")

    # Create chain.json
    chain_link = %{
      previous_hash: nil,
      current_hash: "test-hash-#{run_id}",
      run_id: run_id,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      git_sha: "abc123"
    }
    chain_content = Jason.encode!(chain_link)
    chain_hash = :crypto.hash(:sha256, chain_content) |> Base.encode16(case: :lower)
    chain_data = Map.put(chain_link, :chain_hash, chain_hash)
    chain_path = Path.join(bundle_dir, "chain.json")
    File.write!(chain_path, Jason.encode!(chain_data, pretty: true))

    # Create digests.sha256
    create_bundle_digests(bundle_dir)

    bundle_dir
  end

  def create_tampered_evidence_bundle(evidence_dir) do
    bundle_dir = create_test_evidence_bundle(evidence_dir)

    # Tamper with report.json without updating digests
    report_path = Path.join(bundle_dir, "report.json")
    report = Jason.decode!(File.read!(report_path))
    tampered_report = Map.put(report, "tampered", true)
    File.write!(report_path, Jason.encode!(tampered_report, pretty: true))

    bundle_dir
  end

  defp create_bundle_digests(bundle_dir) do
    files = ["report.json", "report.md", "env.json", "contract.sha256", "chain.json"]

    digest_lines = Enum.map(files, fn file ->
      file_path = Path.join(bundle_dir, file)
      if File.exists?(file_path) do
        content = File.read!(file_path)
        digest = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
        "#{digest}  #{file}"
      end
    end) |> Enum.reject(&is_nil/1)

    manifest_content = Enum.join(digest_lines, "\n")
    manifest_digest = :crypto.hash(:sha256, manifest_content) |> Base.encode16(case: :lower)

    all_lines = ["#{manifest_digest}  MANIFEST" | digest_lines]
    digests_path = Path.join(bundle_dir, "digests.sha256")
    File.write!(digests_path, Enum.join(all_lines, "\n") <> "\n")
  end

  # ============================================================================
  # USER FIXTURES
  # ============================================================================

  def l1_user do
    %{username: "dev", email: "dev@example.com", authority: :l1}
  end

  def l2_user do
    %{username: "quality", email: "quality+quality@example.com", authority: :l2}
  end

  def l3_user do
    %{username: "architect", email: "architect+architect@example.com", authority: :l3}
  end

  def l4_user do
    %{username: "supreme", email: "supreme+supreme@example.com", authority: :l4}
  end

  # ============================================================================
  # ENVIRONMENT HELPERS
  # ============================================================================

  def with_env_var(var, value, fun) do
    original = System.get_env(var)
    System.put_env(var, value)
    try do
      fun.()
    after
      if original do
        System.put_env(var, original)
      else
        System.delete_env(var)
      end
    end
  end

  def with_bypass_env(var, fun) do
    with_env_var(var, "true", fun)
  end

  def clear_all_bypass_envs do
    bypass_vars = [
      "SKIP_QUALITY_GATES", "NO_VERIFY", "BYPASS_QUALITY", "SKIP_PRE_COMMIT",
      "SKIP_QUALITY", "ALLOW_QUALITY_BYPASS", "SKIP_HOOKS", "SKIP_ALL_CHECKS",
      "DISABLE_QUALITY", "QUALITY_BYPASS", "NO_QUALITY_GATES", "BYPASS_GATES",
      "SKIP_GATES", "DISABLE_GATES", "NO_GATES", "QUALITY_SKIP", "GATES_SKIP"
    ]

    Enum.each(bypass_vars, &System.delete_env/1)
  end

  # ============================================================================
  # GIT MOCK HELPERS
  # ============================================================================

  def create_mock_git_hook(hook_dir, hook_name, content \\ nil) do
    File.mkdir_p!(hook_dir)
    hook_path = Path.join(hook_dir, hook_name)

    default_content = """
    #!/bin/bash
    # Quality gate hook
    mix aiad.quality.run --mode prepush
    exit $?
    """

    File.write!(hook_path, content || default_content)
    File.chmod!(hook_path, 0o755)
    hook_path
  end

  def create_bypass_git_hook(hook_dir, hook_name) do
    content = """
    #!/bin/bash
    # Bypassed hook - SKIP_QUALITY_GATES enabled
    exit 0  # bypass quality gates
    """
    create_mock_git_hook(hook_dir, hook_name, content)
  end

  # ============================================================================
  # INCIDENT FIXTURES
  # ============================================================================

  def create_test_incident(incident_dir, type, opts \\ []) do
    incident_id = Keyword.get(opts, :id, generate_id())
    severity = Keyword.get(opts, :severity, :medium)

    incident = %{
      id: incident_id,
      type: type,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      context: %{
        git_sha: "abc123",
        git_branch: "main"
      },
      details: Keyword.get(opts, :details, %{}),
      severity: severity,
      status: Keyword.get(opts, :status, :active),
      remediation_attempts: []
    }

    File.mkdir_p!(incident_dir)
    incident_path = Path.join(incident_dir, "#{incident_id}.json")
    File.write!(incident_path, Jason.encode!(incident, pretty: true))

    incident
  end

  # ============================================================================
  # LOCKDOWN FIXTURES
  # ============================================================================

  def create_test_lockdown(quality_dir, level, reason) do
    lockdown_id = generate_id()

    lockdown_state = %{
      lockdown_id: lockdown_id,
      level: level,
      activated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      reason: reason,
      blocked_operations: get_blocked_ops(level),
      override_requirements: get_override_reqs(level),
      recovery_attempts: 0,
      status: :active
    }

    lockdown_path = Path.join(quality_dir, "lockdown.state")
    File.write!(lockdown_path, Jason.encode!(lockdown_state, pretty: true))

    lockdown_state
  end

  defp get_blocked_ops(:green), do: []
  defp get_blocked_ops(:yellow), do: [:production_deploy, :dependency_update_bulk]
  defp get_blocked_ops(:orange), do: [:git_push_protected, :mix_compile, :production_deploy]
  defp get_blocked_ops(:red), do: [:git_commit, :git_push, :mix_compile, :mix_test, :production_deploy]

  defp get_override_reqs(:green), do: []
  defp get_override_reqs(:yellow), do: [:manual_approval]
  defp get_override_reqs(:orange), do: [:admin_approval, :incident_resolution]
  defp get_override_reqs(:red), do: [:emergency_override, :critical_incident_resolution, :admin_approval]

  # ============================================================================
  # GATE RESULT FIXTURES
  # ============================================================================

  def passing_gate_result(gate_name, opts \\ []) do
    %{
      "name" => gate_name,
      "passed" => true,
      "duration_ms" => Keyword.get(opts, :duration_ms, 1000),
      "violations" => [],
      "error" => nil
    }
  end

  def failing_gate_result(gate_name, violations \\ [], opts \\ []) do
    default_violations = [
      %{"type" => "error", "message" => "Test violation", "file" => "test.ex"}
    ]

    %{
      "name" => gate_name,
      "passed" => false,
      "duration_ms" => Keyword.get(opts, :duration_ms, 1000),
      "violations" => if(Enum.empty?(violations), do: default_violations, else: violations),
      "error" => Keyword.get(opts, :error)
    }
  end

  # ============================================================================
  # ASSERTION HELPERS
  # ============================================================================

  def assert_file_exists(path) do
    assert File.exists?(path), "Expected file to exist: #{path}"
  end

  def assert_file_not_exists(path) do
    refute File.exists?(path), "Expected file NOT to exist: #{path}"
  end

  def assert_json_file_contains(path, key, expected_value) do
    content = File.read!(path) |> Jason.decode!()
    actual = get_in(content, List.wrap(key))
    assert actual == expected_value, "Expected #{inspect(key)} to be #{inspect(expected_value)}, got #{inspect(actual)}"
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  def generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  def calculate_digest(content) do
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end

  def wait_for(condition_fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    interval = Keyword.get(opts, :interval, 100)
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for(condition_fun, deadline, interval)
  end

  defp do_wait_for(condition_fun, deadline, interval) do
    if condition_fun.() do
      :ok
    else
      if System.monotonic_time(:millisecond) >= deadline do
        {:error, :timeout}
      else
        :timer.sleep(interval)
        do_wait_for(condition_fun, deadline, interval)
      end
    end
  end
end

# Import helpers into test modules
defmodule MQO.TestCase do
  use ExUnit.CaseTemplate

  using do
    quote do
      import MQO.TestHelpers
      alias Prismatic.AIAD.Quality.{
        TamperDetector,
        DigestCalculator,
        EvidenceGenerator,
        LockdownCoordinator,
        IncidentEngine,
        AdaptiveStrictnessEngine,
        MCPEventCoordinator
      }
      alias Prismatic.AIAD.Quality.Guards.{
        AuthorityValidator,
        BypassDetector,
        PermissionEnforcer,
        TamperGuard
      }
    end
  end

  setup do
    quality_dir = MQO.TestHelpers.setup_test_quality_directory()
    MQO.TestHelpers.clear_all_bypass_envs()

    on_exit(fn ->
      MQO.TestHelpers.cleanup_test_directories()
      MQO.TestHelpers.clear_all_bypass_envs()
    end)

    {:ok, quality_dir: quality_dir}
  end
end
