defmodule AppIde.AIAD.QualityDNATest do
  use ExUnit.Case, async: true

  alias AppIde.AIAD.QualityDNA

  @fixture_root Path.join([
                  System.tmp_dir!(),
                  "app_ide_quality_dna_test_#{:rand.uniform(100_000)}"
                ])

  setup do
    quality_dir = Path.join(@fixture_root, ".claude/quality-dna")
    File.mkdir_p!(quality_dir)

    quality_state = %{
      "quality_score" => 100,
      "enforcement_level" => "optimal",
      "emergency_blocks_active" => false,
      "check_count" => 5,
      "auto_evolution_count" => 2,
      "last_check" => "2026-02-11T12:00:00.000000Z",
      "generated_at" => "2026-02-11T12:05:00.000000Z",
      "guardian_version" => "1.0.0",
      "platform_state" => %{
        "warning_threshold" => 98,
        "check_interval_minutes" => 5,
        "quality_floor" => 95
      }
    }

    File.write!(
      Path.join(quality_dir, "current-state.json"),
      Jason.encode!(quality_state)
    )

    # Start anonymous process to avoid conflict with supervised named process
    test_name = :"quality_dna_test_#{:rand.uniform(100_000)}"
    {:ok, pid} = QualityDNA.start_link(project_root: @fixture_root, name: test_name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
      File.rm_rf!(@fixture_root)
    end)

    %{pid: pid, test_name: test_name}
  end

  describe "current_state/0" do
    test "returns the quality state", %{pid: pid} do
      state = GenServer.call(pid, :current_state, 5_000)

      assert state.quality_score == 100
      assert state.enforcement_level == "optimal"
      assert state.emergency_blocks_active == false
      assert state.check_count == 5
      assert state.auto_evolution_count == 2
      assert state.guardian_version == "1.0.0"
      assert is_map(state.platform_state)
    end

    test "returns parsed last_check datetime", %{pid: pid} do
      state = GenServer.call(pid, :current_state, 5_000)
      assert %DateTime{} = state.last_check
      assert state.last_check.year == 2026
    end
  end

  describe "quality_score" do
    test "returns quality score from state", %{pid: pid} do
      state = GenServer.call(pid, :current_state, 5_000)
      assert state.quality_score == 100
      assert is_integer(state.quality_score)
    end
  end

  describe "at_risk check" do
    test "quality at 100 is not at risk", %{pid: pid} do
      state = GenServer.call(pid, :current_state, 5_000)
      refute state.quality_score < 98
    end
  end

  describe "reload" do
    test "reloads state from disk", %{pid: pid} do
      # Modify the quality file
      quality_dir = Path.join(@fixture_root, ".claude/quality-dna")

      File.write!(
        Path.join(quality_dir, "current-state.json"),
        Jason.encode!(%{
          "quality_score" => 95,
          "enforcement_level" => "warning",
          "emergency_blocks_active" => false,
          "check_count" => 10,
          "auto_evolution_count" => 3
        })
      )

      GenServer.cast(pid, :reload)

      # Wait for cast to process
      Process.sleep(100)

      state = GenServer.call(pid, :current_state, 5_000)
      assert state.quality_score == 95
      assert state.enforcement_level == "warning"
    end
  end

  describe "missing quality file" do
    test "handles missing file gracefully" do
      empty_root = Path.join(System.tmp_dir!(), "empty_quality_#{:rand.uniform(100_000)}")
      File.mkdir_p!(empty_root)

      test_name = :"quality_dna_empty_#{:rand.uniform(100_000)}"
      {:ok, pid2} = QualityDNA.start_link(project_root: empty_root, name: test_name)

      state = GenServer.call(pid2, :current_state, 5_000)
      assert state.quality_score == 0
      assert state.enforcement_level == "unknown"

      GenServer.stop(pid2)
      File.rm_rf!(empty_root)
    end
  end

  describe "invalid JSON" do
    test "handles corrupt JSON gracefully", %{pid: pid} do
      quality_dir = Path.join(@fixture_root, ".claude/quality-dna")

      File.write!(
        Path.join(quality_dir, "current-state.json"),
        "not valid json {{"
      )

      GenServer.cast(pid, :reload)
      Process.sleep(100)

      # Should retain previous valid state
      state = GenServer.call(pid, :current_state, 5_000)
      assert is_integer(state.quality_score)
    end
  end
end
