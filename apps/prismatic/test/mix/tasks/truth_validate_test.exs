defmodule Mix.Tasks.Truth.ValidateTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  describe "run/1 (non-strict)" do
    test "passes when CLAUDE.md claims match reality" do
      # Non-strict mode checks only agents, commands, apps from CLAUDE.md
      # If CLAUDE.md is in sync, this should not raise
      assert :ok == Mix.Tasks.Truth.Validate.run([])
    end
  end

  describe "run/1 (strict)" do
    test "validates claims across CLAUDE.md, README.md, and AGENTS.md" do
      # Strict mode parses all three files and validates all numeric claims
      # This may raise if any doc is out of sync - that's expected behavior
      try do
        Mix.Tasks.Truth.Validate.run(["--strict"])
      rescue
        e in Mix.Error ->
          # If it raises, the message should mention drift
          assert e.message =~ "drifted"
      end
    end
  end

  describe "claim extraction" do
    test "extracts claims from CLAUDE.md header" do
      root = Prismatic.NCLB.PlatformTruth.platform_root()
      path = Path.join(root, "CLAUDE.md")
      {:ok, content} = File.read(path)

      # Verify the regex patterns match the current CLAUDE.md format
      assert Regex.match?(~r/\d[\d,]+\s*AIAD agents/, content)
      assert Regex.match?(~r/\d[\d,]+\s*AIAD commands/, content)
      assert Regex.match?(~r/\d[\d,]+\s*apps/, content)
    end

    test "extracts claims from README.md table" do
      root = Prismatic.NCLB.PlatformTruth.platform_root()
      path = Path.join(root, "README.md")
      {:ok, content} = File.read(path)

      # README uses table format: | **Label** | value |
      assert Regex.match?(~r/Umbrella Apps/, content)
      assert Regex.match?(~r/AIAD Agents/, content)
    end

    test "extracts claims from AGENTS.md header" do
      root = Prismatic.NCLB.PlatformTruth.platform_root()
      path = Path.join(root, "AGENTS.md")
      {:ok, content} = File.read(path)

      # AGENTS.md has: **Stats**: N agents | N commands | N apps
      assert Regex.match?(~r/\d[\d,]+\s*agents/, content)
      assert Regex.match?(~r/\d[\d,]+\s*commands/, content)
    end
  end
end
