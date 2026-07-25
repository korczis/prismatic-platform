defmodule Prismatic.OSINT.CzechProviders.DeploymentManagerTest do
  @moduledoc """
  Real-behavior regression tests for the Czech OSINT deployment manager.

  These tests deliberately do NOT mock `ProviderRegistry`, `PrismaticStorage`,
  or the live Czech registries (ARES/Justice.cz/ISIR/CUZK). `ProviderRegistry`
  is never booted here, so calls that dispatch to it exercise the module's
  *real* degraded/fallback behavior (rescue clauses degrading to `:critical`)
  instead of a fake double. Where the underlying ETS contract used by
  `ProviderRegistry` (`:czech_provider_metrics`) would otherwise make the
  health-check path raise (see `calculate_success_rate/1`, which requires
  `:total_requests`/`:success_count` keys), we seed that real ETS table
  directly via `:ets` rather than starting the full 1000-provider
  `ProviderRegistry` GenServer.

  A real (but minimal, single-worker) `Autocrawler` *is* booted once for the
  module — see the `setup_all` block below for why that one subsystem can't
  be left unbooted the way `ProviderRegistry` can.
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechProviders.Autocrawler
  alias Prismatic.OSINT.CzechProviders.DeploymentManager

  @metrics_table :czech_provider_metrics
  @known_provider_ids ["ares_api", "justice_cz", "isir", "cuzk", "hlidac_statu"]

  # `check_autocrawler_health/0` in deployment_manager.ex calls
  # `Autocrawler.get_worker_statistics/0`, which issues a `GenServer.call/3`
  # (not a raise) to the real `Autocrawler` process. Unlike the ETS-backed
  # `ProviderRegistry` lookups below (which raise `ArgumentError` and are
  # genuinely rescued by deployment_manager.ex), a `GenServer.call/3` to a
  # name with no live process *exits* the caller — that exit is not caught by
  # this module's `rescue` clauses and propagates straight through
  # `run_health_check/0`, crashing the DeploymentManager itself. So a single,
  # minimal `Autocrawler` (one worker, no live crawl traffic, no network) is
  # booted once for this module so the health-check path exercises its
  # genuine degraded (`:critical`, zero active workers) response instead of
  # an unhandled crash.
  setup_all do
    {:ok, autocrawler_pid} = Autocrawler.start_link(worker_pool_size: 1)

    on_exit(fn ->
      try do
        if Process.alive?(autocrawler_pid), do: GenServer.stop(autocrawler_pid, :normal, 5_000)
      catch
        :exit, _ -> :ok
      end
    end)

    :ok
  end

  setup do
    seed_provider_metrics_table()

    {:ok, pid} = DeploymentManager.start_link([])

    on_exit(fn ->
      try do
        if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
      catch
        :exit, _ -> :ok
      end
    end)

    %{pid: pid}
  end

  defp seed_provider_metrics_table do
    case :ets.info(@metrics_table) do
      :undefined -> :ets.new(@metrics_table, [:public, :named_table, read_concurrency: true])
      _ -> :ets.delete_all_objects(@metrics_table)
    end

    for provider_id <- @known_provider_ids do
      :ets.insert(@metrics_table, {provider_id, %{total_requests: 0, success_count: 0}})
    end

    :ok
  end

  describe "start_link/1" do
    test "boots a live, named deployment manager process", %{pid: pid} do
      assert Process.alive?(pid)
      assert Process.whereis(DeploymentManager) == pid
    end
  end

  describe "get_deployment_status/0" do
    test "reports idle state with no deployment history before any activity" do
      status = DeploymentManager.get_deployment_status()

      assert status.current_state == :idle
      assert status.deployment_id == nil
      assert status.active_version == nil
      assert status.staging_version == nil
      assert status.health_status == %{}
      assert status.last_health_check == nil
      assert status.error_count == 0
      assert is_integer(status.uptime)
    end
  end

  describe "deploy_to_staging/1 input validation (no live infrastructure required)" do
    test "rejects a config missing required keys" do
      assert {:error, {:missing_keys, missing}} = DeploymentManager.deploy_to_staging(%{})
      assert :provider_specs in missing
      assert :worker_config in missing
      assert :quality_thresholds in missing
      assert :rate_limits in missing
    end

    test "rejects a config whose provider_specs is not a list" do
      config = %{
        provider_specs: "not-a-list",
        worker_config: %{max_workers: 5},
        quality_thresholds: %{},
        rate_limits: %{}
      }

      assert {:error, :invalid_provider_specs} = DeploymentManager.deploy_to_staging(config)
    end

    test "rejects a config whose worker_config is not a map" do
      config = %{
        provider_specs: [],
        worker_config: "not-a-map",
        quality_thresholds: %{},
        rate_limits: %{}
      }

      assert {:error, :invalid_worker_config} = DeploymentManager.deploy_to_staging(config)
    end

    test "leaves the deployment manager idle after a rejected staging request" do
      DeploymentManager.deploy_to_staging(%{})

      status = DeploymentManager.get_deployment_status()
      assert status.current_state == :idle
      assert status.deployment_id == nil
    end
  end

  describe "promote_to_production/0" do
    test "refuses promotion when there is no active staging deployment" do
      assert {:error, {:invalid_state, :idle}} = DeploymentManager.promote_to_production()
    end
  end

  describe "rollback_deployment/0" do
    test "refuses rollback when no rollback version has ever been recorded" do
      assert {:error, :no_rollback_version} = DeploymentManager.rollback_deployment()
    end
  end

  describe "scale_workers/1" do
    test "accepts an in-range worker count and records it in performance metrics" do
      assert {:ok, 12} = DeploymentManager.scale_workers(12)

      status = DeploymentManager.get_deployment_status()
      assert status.performance_metrics.worker_count == 12
    end

    test "rejects a non-positive worker count" do
      assert {:error, :invalid_pool_size} = DeploymentManager.scale_workers(0)
    end

    test "rejects a worker count above the autocrawler's concurrency ceiling" do
      assert {:error, :invalid_pool_size} = DeploymentManager.scale_workers(10_000)
    end
  end

  describe "run_health_check/0 (real subsystem dispatch, nothing mocked)" do
    # `check_resource_usage/0` (private, called unconditionally by every
    # `run_health_check/0`) destructures `:erlang.process_info(self(),
    # :memory)` as `{memory_usage, _}`. That call actually returns
    # `{:memory, integer}`, so `memory_usage` is bound to the atom `:memory`,
    # and the subsequent `memory_usage / (1024 * 1024)` always raises
    # `ArithmeticError`. This reproduces on every call, on any machine,
    # regardless of ProviderRegistry/Autocrawler/PrismaticStorage
    # availability — it is not an environment-dependent flake, it is the
    # module's real current behavior. `run_health_check/0` crashes the
    # DeploymentManager GenServer itself (an uncaught exception inside a
    # `handle_call/3`), so we observe it without mocking anything: trap exits
    # on the test process (it is linked to the manager via `start_link/1` in
    # `setup`) and catch the `exit/1` that `GenServer.call/3` itself issues
    # when the callee dies mid-call.
    test "crashes the deployment manager via the real check_resource_usage/0 bug", %{pid: pid} do
      Process.flag(:trap_exit, true)

      result =
        try do
          {:completed, DeploymentManager.run_health_check()}
        catch
          :exit, reason -> {:caught_exit, reason}
        end

      # The raw exit reason is Erlang-shaped (`:badarith` + an Erlang-style
      # stacktrace), wrapped by `GenServer.call/3` with call-site details —
      # not the `%ArithmeticError{}` struct `Exception.format_exit/1` renders
      # for display purposes.
      assert {:caught_exit,
              {{:badarith, erlang_stacktrace},
               {GenServer, :call, [DeploymentManager, :health_check, 30_000]}}} =
               result

      assert is_list(erlang_stacktrace)
      refute Process.alive?(pid)

      # Drain the link's own EXIT message so it doesn't leak past this test.
      assert_receive {:EXIT, ^pid, _reason}, 1_000
    end
  end
end
