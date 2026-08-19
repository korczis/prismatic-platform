defmodule Mix.Tasks.Truth.ValidateTest do
  @moduledoc """
  Coverage for documentation claim validation.

  This suite previously asserted that English-only regexes matched the
  top-level documents. Platform doctrine requires Czech prose in those files,
  so the assertions had quietly become false: `546 AIAD agentů` does not match
  `AIAD agents`. The extractor is now bilingual, and these tests check that it
  reads the documents as they actually are.
  """
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  alias Prismatic.NCLB.Inventory.ClaimExtractor
  alias Prismatic.NCLB.PlatformTruth

  describe "claim extraction from live documents" do
    test "reads the Czech statistics line in CLAUDE.md" do
      claims = read_claims("CLAUDE.md")
      facts = MapSet.new(claims, & &1.fact)

      # The English-only extractor found none of these.
      assert MapSet.member?(facts, "aiad_agents")
      assert MapSet.member?(facts, "umbrella_apps")
    end

    test "reads AGENTS.md regardless of which language it uses" do
      claims = read_claims("AGENTS.md")

      assert Enum.any?(claims, &(&1.fact == "aiad_agents"))
    end

    test "every extracted claim carries a positive value and a line number" do
      for doc <- ~w(CLAUDE.md AGENTS.md README.md), claim <- read_claims(doc) do
        assert claim.value > 0, "#{doc}:#{claim.line} extracted a non-positive value"
        assert claim.line > 0
        assert is_binary(claim.text)
      end
    end
  end

  describe "validate_document/1" do
    test "an unreadable path is an error, never a silent pass" do
      # The previous validator substituted its own computed values when a
      # document yielded no claims, so a parse failure read as success.
      assert {:error, _} = PlatformTruth.validate_document("no/such/file.md")
    end

    test "reports the fact, the claimed value, and the actual value on drift" do
      dir = Path.join(System.tmp_dir!(), "truth-validate-#{System.unique_integer([:positive])}")
      File.mkdir_p!(dir)
      path = Path.join(dir, "DRIFT.md")
      actual = PlatformTruth.compute_agents().count
      File.write!(path, "The platform ships #{actual + 7} AIAD agents.")
      on_exit(fn -> File.rm_rf!(dir) end)

      assert {:drift, [entry]} = PlatformTruth.validate_document(path)
      assert entry.fact == "aiad_agents"
      assert entry.claimed == actual + 7
      assert entry.actual == actual
    end

    test "a dated claim is left alone" do
      dir = Path.join(System.tmp_dir!(), "truth-hist-#{System.unique_integer([:positive])}")
      File.mkdir_p!(dir)
      path = Path.join(dir, "HISTORY.md")
      File.write!(path, "On 2026-05-23 the platform had 92 umbrella apps.")
      on_exit(fn -> File.rm_rf!(dir) end)

      # Historical records stay accurate for their revision; rewriting them to
      # today's number would destroy history rather than remove drift.
      assert {:ok, 0} = PlatformTruth.validate_document(path)
    end
  end

  describe "run/1" do
    test "either passes or reports drift, and never crashes" do
      result =
        try do
          Mix.Tasks.Truth.Validate.run([])
        rescue
          e in Mix.Error -> {:drifted, e.message}
        end

      case result do
        {:drifted, message} -> assert is_binary(message)
        other -> assert other in [:ok, nil]
      end
    end
  end

  defp read_claims(doc) do
    PlatformTruth.platform_root()
    |> Path.join(doc)
    |> ClaimExtractor.extract_file()
  end
end
