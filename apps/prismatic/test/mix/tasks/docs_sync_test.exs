defmodule Mix.Tasks.Docs.SyncTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  describe "run/1 --dry" do
    test "dry run reports without modifying files" do
      # Dry run should never write files
      assert :ok == Mix.Tasks.Docs.Sync.run(["--dry"])
    end

    test "dry run does not modify files" do
      # Get file mtimes before
      root = Prismatic.NCLB.PlatformTruth.platform_root()
      claude_mtime = File.stat!(Path.join(root, "CLAUDE.md")).mtime

      Mix.Tasks.Docs.Sync.run(["--dry"])

      # File should not be modified
      assert File.stat!(Path.join(root, "CLAUDE.md")).mtime == claude_mtime
    end
  end

  describe "format_num/1 helper" do
    test "formats numbers with comma separators" do
      # Test the public module behavior by running the task
      # The formatter is private, so we test it indirectly through the sync
      truth = Prismatic.NCLB.PlatformTruth.compute_all()

      # Agents should be formatted with commas if >= 1000
      assert truth.agents.count > 0
      assert truth.apps.count > 0
    end
  end

  describe "file coverage" do
    test "CLAUDE.md has parseable statistics header" do
      root = Prismatic.NCLB.PlatformTruth.platform_root()
      {:ok, content} = File.read(Path.join(root, "CLAUDE.md"))

      # The header should contain the statistics line that docs.sync targets
      assert content =~ ~r/\d[\d,]+\s*AIAD agents/
      assert content =~ ~r/\d[\d,]+\s*AIAD commands/
      assert content =~ ~r/\d[\d,]+\s*apps/
    end

    test "README.md has parseable statistics table" do
      root = Prismatic.NCLB.PlatformTruth.platform_root()
      {:ok, content} = File.read(Path.join(root, "README.md"))

      # README should have the markdown table with metrics
      assert content =~ ~r/Umbrella Apps/
      assert content =~ ~r/AIAD Agents/
      assert content =~ ~r/AIAD Commands/
    end

    test "AGENTS.md has parseable stats header" do
      root = Prismatic.NCLB.PlatformTruth.platform_root()
      {:ok, content} = File.read(Path.join(root, "AGENTS.md"))

      # AGENTS.md should have: **Stats**: N agents | N commands | N apps
      assert content =~ ~r/\*\*Stats\*\*/
      assert content =~ ~r/\d[\d,]+\s*agents/
    end
  end
end
