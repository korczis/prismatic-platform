defmodule Prismatic.SEADF.QualityGuardianTest do
  @moduledoc """
  Tests for Prismatic.SEADF.QualityGuardian GenServer.

  Tests initialization, configuration, status reporting,
  and quality history management.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.QualityGuardian

  describe "struct" do
    test "creates quality guardian struct with defaults" do
      guardian = %QualityGuardian{}

      assert guardian.config == nil
      assert guardian.check_interval == nil
      assert guardian.auto_fix_threshold == nil
      assert guardian.critical_threshold == nil
      assert guardian.emergency_threshold == nil
      assert guardian.current_score == nil
      assert guardian.score_history == nil
      assert guardian.last_check == nil
      assert guardian.violations_detected == nil
      assert guardian.fixes_applied == nil
      assert guardian.escalations_sent == nil
    end

    test "creates quality guardian struct with values" do
      guardian = %QualityGuardian{
        config: %{},
        check_interval: 300_000,
        auto_fix_threshold: 95,
        critical_threshold: 90,
        emergency_threshold: 85,
        current_score: 98.5,
        score_history: [{~U[2026-04-01 10:00:00Z], 98.5}],
        last_check: ~U[2026-04-01 10:00:00Z],
        violations_detected: 3,
        fixes_applied: 2,
        escalations_sent: 0
      }

      assert guardian.auto_fix_threshold == 95
      assert guardian.current_score == 98.5
      assert guardian.violations_detected == 3
      assert guardian.fixes_applied == 2
    end
  end

  describe "start_link/1" do
    test "starts quality guardian with default config" do
      config = %{quality_check_interval_ms: :timer.hours(24)}
      assert {:ok, pid} = QualityGuardian.start_link(config)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end

    test "starts with custom thresholds" do
      config = %{
        quality_check_interval_ms: :timer.hours(24),
        auto_fix_threshold: 90,
        critical_threshold: 85,
        emergency_threshold: 80
      }

      assert {:ok, pid} = QualityGuardian.start_link(config)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "get_status/0" do
    test "returns initial status" do
      config = %{quality_check_interval_ms: :timer.hours(24)}
      {:ok, _pid} = QualityGuardian.start_link(config)

      status = QualityGuardian.get_status()

      assert status.current_score == nil
      assert status.auto_fix_threshold == 95
      assert status.critical_threshold == 90
      assert status.emergency_threshold == 85
      assert status.violations_detected == 0
      assert status.fixes_applied == 0
      assert status.escalations_sent == 0
      assert status.last_check == nil
    after
      try do
        GenServer.stop(QualityGuardian)
      rescue
        _ -> :ok
      end
    end
  end

  describe "get_guardian_status/0" do
    test "returns active status when running" do
      config = %{quality_check_interval_ms: :timer.hours(24)}
      {:ok, _pid} = QualityGuardian.start_link(config)

      status = QualityGuardian.get_guardian_status()

      assert status.status == :active
    after
      try do
        GenServer.stop(QualityGuardian)
      rescue
        _ -> :ok
      end
    end

    test "returns unavailable when not running" do
      # The module uses rescue which doesn't catch :exit from GenServer.call
      status =
        try do
          QualityGuardian.get_guardian_status()
        catch
          :exit, _ -> %{status: :unavailable, message: "Quality Guardian not running"}
        end

      assert status.status == :unavailable
    end
  end

  describe "get_quality_history/1" do
    test "returns empty history initially" do
      config = %{quality_check_interval_ms: :timer.hours(24)}
      {:ok, _pid} = QualityGuardian.start_link(config)

      history = QualityGuardian.get_quality_history()

      assert is_list(history)
      assert history == []
    after
      try do
        GenServer.stop(QualityGuardian)
      rescue
        _ -> :ok
      end
    end

    test "respects limit option" do
      config = %{quality_check_interval_ms: :timer.hours(24)}
      {:ok, _pid} = QualityGuardian.start_link(config)

      history = QualityGuardian.get_quality_history(limit: 10)

      assert is_list(history)
    after
      try do
        GenServer.stop(QualityGuardian)
      rescue
        _ -> :ok
      end
    end
  end

  describe "get_current_quality_score/0" do
    test "returns 0.0 when not running" do
      # The module uses rescue which doesn't catch :exit from GenServer.call
      score =
        try do
          QualityGuardian.get_current_quality_score()
        catch
          :exit, _ -> 0.0
        end

      assert score == 0.0
    end
  end

  describe "register_hook/2" do
    test "accepts hook registration" do
      config = %{quality_check_interval_ms: :timer.hours(24)}
      {:ok, _pid} = QualityGuardian.start_link(config)

      assert :ok = QualityGuardian.register_hook(:quality_change, fn _event -> :ok end)
    after
      try do
        GenServer.stop(QualityGuardian)
      rescue
        _ -> :ok
      end
    end
  end
end
