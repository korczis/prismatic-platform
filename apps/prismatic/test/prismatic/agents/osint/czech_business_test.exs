defmodule Prismatic.Agents.Osint.CzechBusinessTest do
  @moduledoc """
  Tests for the Czech ARES business intelligence agent: input
  validation/normalization (deterministic, no network), the ADR-028
  artifact-persistence success path (deterministic, via
  `persist_ares_artifact/2` called directly with synthetic ARES-shaped
  data -- no network dependency of its own), and the persistence failure
  branch (`:live_network`-tagged, since reaching it requires a real ARES
  round-trip first). The full pipeline including the live ARES HTTP call
  itself (agent -> collector -> synthesizer -> claim -> artifact) is
  exercised end-to-end by `Prismatic.Investigations.GoldenPathCustodyWalkTest`,
  also tagged `:live_network`.

  `async: false` because the `:live_network`-tagged test below mutates the
  global `:prismatic_osint_core, :repo` Application env.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Agents.Osint.CzechBusiness
  alias PrismaticOsintCore.ProvenanceArtifacts

  describe "configured?/0" do
    test "ARES is a public API and is always considered configured" do
      assert CzechBusiness.configured?() == true
    end
  end

  describe "execute/2 - invalid input (no network call required)" do
    # Note: normalize_ico/1 strips whitespace then left-pads with zeros to 8
    # digits, so inputs like "" or "1" normalize into a well-formed 8-digit
    # string and WOULD reach the network — these cases are intentionally
    # excluded here. Every case below stays invalid-format after
    # normalization (non-digit characters, or wrong digit count that padding
    # cannot fix), so `fetch_ares_data/1` is never invoked.

    test "rejects a non-numeric IČO without making an HTTP request" do
      assert {:ok, result} = CzechBusiness.execute("not-an-ico", %{})

      assert result.agent_id == "czech_business_intelligence_specialist"
      assert result.data.valid_format == false
      assert result.data.error == "Invalid IČO format"
      # No artifact is persisted for a request that never reaches ARES.
      refute Map.has_key?(result, :artifact_hash)
    end

    test "rejects an 8-character string containing letters" do
      assert {:ok, result} = CzechBusiness.execute("abc12345", %{})
      assert result.data.valid_format == false
    end

    test "rejects a too-long numeric string (padding cannot shrink it)" do
      assert {:ok, result} = CzechBusiness.execute("123456789012", %{})
      assert result.data.valid_format == false
    end

    test "non-binary identifier returns an error tuple" do
      assert {:error, :invalid_ico} = CzechBusiness.execute(12_345_678, %{})
      assert {:error, :invalid_ico} = CzechBusiness.execute(nil, %{})
    end
  end

  describe "persist_ares_artifact/2 - deterministic, no network" do
    # ADR-028's artifact-persistence success path (given ARES data already
    # fetched) needs CI coverage that doesn't depend on a live ares.gov.cz
    # round-trip -- see the moduledoc and the AI review gate finding (P1)
    # that flagged the happy path as having zero deterministic coverage
    # once :live_network was excluded from the default test run. This
    # exercises the real ProvenanceArtifacts persistence call with a
    # synthetic, ARES-shaped payload instead of a live fetch.
    test "creates a real, verifiable provenance artifact and returns its hash" do
      synthetic_ares_data = %{
        "ico" => "00177041",
        "obchodniJmeno" => "Česká národní banka",
        "pravniForma" => "801",
        "datumVzniku" => "1993-01-01"
      }

      hash = CzechBusiness.persist_ares_artifact("00177041", synthetic_ares_data)

      assert is_binary(hash)
      assert {:ok, artifact} = ProvenanceArtifacts.get_by_hash(hash)
      assert artifact.source_id == "czech-business-ares"
      assert artifact.raw_data == synthetic_ares_data
      assert :ok = ProvenanceArtifacts.verify_integrity(artifact)
    end

    test "returns nil and does not raise when the repo is unavailable" do
      previous_repo = Application.get_env(:prismatic_osint_core, :repo)
      Application.put_env(:prismatic_osint_core, :repo, nil)
      on_exit(fn -> Application.put_env(:prismatic_osint_core, :repo, previous_repo) end)

      assert CzechBusiness.persist_ares_artifact("00177041", %{"obchodniJmeno" => "Test"}) == nil
    end
  end

  @real_ico "00177041"

  describe "execute/2 - ARES succeeds but provenance persistence fails" do
    @describetag :live_network

    test "still returns {:ok, result} with a nil artifact_hash, not an error" do
      previous_repo = Application.get_env(:prismatic_osint_core, :repo)
      # Force ProvenanceArtifacts.create_from_raw/1 to fail deterministically
      # with :repo_unavailable, simulating the safety-critical degradation
      # path: ARES itself is reachable, but the provenance write fails.
      Application.put_env(:prismatic_osint_core, :repo, nil)
      on_exit(fn -> Application.put_env(:prismatic_osint_core, :repo, previous_repo) end)

      assert {:ok, result} = CzechBusiness.execute(@real_ico, %{})

      # The ARES call itself must still have succeeded (real data present).
      assert result.data.company_name != nil
      # But no artifact could be persisted, so no hash is available — the
      # agent must degrade gracefully rather than raising or erroring out.
      assert result.artifact_hash == nil
      assert result.metadata.artifact_hash == nil
    end
  end
end
