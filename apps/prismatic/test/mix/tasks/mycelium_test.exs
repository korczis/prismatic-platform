defmodule Mix.Tasks.MyceliumTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  describe "Mix.Tasks.Mycelium" do
    test "run/1 outputs toolchain status" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.run([]) end)

      assert output =~ "PRISMATIC MYCELIAL TOOLCHAIN STATUS"
      assert output =~ "Tool Inventory:"
      assert output =~ "Mix Tasks:"
      assert output =~ "Just Recipes:"
      assert output =~ "Shell Scripts:"
      assert output =~ "Git Hooks:"
      assert output =~ "AIAD Agents:"
      assert output =~ "Mycelial Connections:"
      assert output =~ "Quick Commands:"
      assert output =~ "Mycelial network active"
    end

    test "run/1 shows counts for tools" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.run([]) end)

      # Mix Tasks should always be found (we're in apps/prismatic)
      refute output =~ "Mix Tasks:     0"
      # Other counts depend on cwd - just verify format is correct
      assert output =~ ~r/Shell Scripts: \d+/
      assert output =~ ~r/Git Hooks:     \d+/
      assert output =~ ~r/AIAD Agents:   \d+/
    end
  end

  describe "Mix.Tasks.Mycelium.Discover" do
    test "run/1 with no args discovers all tools" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Discover.run([]) end)

      assert output =~ "MIX TASKS"
      assert output =~ "JUST RECIPES"
      assert output =~ "SHELL SCRIPTS"
      assert output =~ "GIT HOOKS"
      assert output =~ "AIAD AGENTS"
    end

    test "run/1 with --mix only shows mix tasks" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Discover.run(["--mix"]) end)

      assert output =~ "MIX TASKS"
      refute output =~ "JUST RECIPES"
      refute output =~ "SHELL SCRIPTS"
      refute output =~ "GIT HOOKS"
      refute output =~ "AIAD AGENTS"
    end

    test "run/1 with --just only shows just recipes" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Discover.run(["--just"]) end)

      refute output =~ "MIX TASKS"
      assert output =~ "JUST RECIPES"
      refute output =~ "SHELL SCRIPTS"
      refute output =~ "GIT HOOKS"
      refute output =~ "AIAD AGENTS"
    end

    test "run/1 with --scripts only shows scripts" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Discover.run(["--scripts"]) end)

      refute output =~ "MIX TASKS"
      refute output =~ "JUST RECIPES"
      assert output =~ "SHELL SCRIPTS"
      refute output =~ "GIT HOOKS"
      refute output =~ "AIAD AGENTS"
    end

    test "run/1 with --hooks only shows hooks" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Discover.run(["--hooks"]) end)

      refute output =~ "MIX TASKS"
      refute output =~ "JUST RECIPES"
      refute output =~ "SHELL SCRIPTS"
      assert output =~ "GIT HOOKS"
      refute output =~ "AIAD AGENTS"
    end

    test "run/1 with --aiad only shows agents" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Discover.run(["--aiad"]) end)

      refute output =~ "MIX TASKS"
      refute output =~ "JUST RECIPES"
      refute output =~ "SHELL SCRIPTS"
      refute output =~ "GIT HOOKS"
      assert output =~ "AIAD AGENTS"
    end

    test "run/1 returns :ok" do
      capture_io(fn ->
        assert :ok = Mix.Tasks.Mycelium.Discover.run([])
      end)
    end
  end

  describe "Mix.Tasks.Mycelium.Tasks" do
    test "run/1 lists all task categories" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Tasks.run([]) end)

      assert output =~ "MIX TASK REGISTRY"
      assert output =~ "Total:"
      assert output =~ "custom Mix tasks"
    end

    test "run/1 with filter filters categories" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Tasks.run(["archer"]) end)

      # Output structure should be consistent regardless of task count
      assert output =~ "MIX TASK REGISTRY"
      assert output =~ "Total:"
      # Should not show unrelated categories (like Blackboard doesn't contain "archer")
    end

    test "run/1 with --count shows only counts" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Tasks.run(["--count"]) end)

      assert output =~ "MIX TASK REGISTRY"
      assert output =~ "Total:"
      # Should show category names with counts but not individual tasks
      assert output =~ "tasks)"
    end

    test "run/1 returns :ok" do
      capture_io(fn ->
        assert :ok = Mix.Tasks.Mycelium.Tasks.run([])
      end)
    end
  end

  describe "Mix.Tasks.Mycelium.Network" do
    test "run/1 displays network topology" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Network.run([]) end)

      assert output =~ "MYCELIAL NETWORK TOPOLOGY"
      assert output =~ "Justfile"
      assert output =~ "Central Hub"
      assert output =~ "Mix Tasks"
      assert output =~ "Git Hooks"
      assert output =~ "Scripts"
      assert output =~ "AIAD"
    end

    test "run/1 shows connections explanation" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Network.run([]) end)

      assert output =~ "Connections:"
      assert output =~ "Justfile orchestrates all tools"
      assert output =~ "Mix tasks provide Elixir functionality"
      assert output =~ "Git hooks enforce quality gates"
      assert output =~ "Scripts handle complex automation"
      assert output =~ "AIAD provides AI agent behaviors"
    end

    test "run/1 shows entry points" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Network.run([]) end)

      assert output =~ "Entry Points:"
      assert output =~ "just"
      assert output =~ "mix"
      assert output =~ ".aiad"
    end

    test "run/1 shows quick commands" do
      output = capture_io(fn -> Mix.Tasks.Mycelium.Network.run([]) end)

      assert output =~ "Quick Commands:"
      assert output =~ "just status"
      assert output =~ "just discover"
      assert output =~ "mix mycelium"
      assert output =~ "mix mycelium.tasks"
    end
  end
end
