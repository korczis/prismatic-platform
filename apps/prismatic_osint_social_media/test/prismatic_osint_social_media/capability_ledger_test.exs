defmodule PrismaticOsintSocialMedia.CapabilityLedgerTest do
  @moduledoc """
  Keeps `priv/capability_ledger.json` honest.

  The ledger previously carried hand-typed `"range_validation": "PASSED"` /
  `"live_validation": "VERIFIED"` strings that no code computed, while nothing
  loaded the file at all. These tests make the ledger load-bearing: it must
  parse, it must agree with the taxonomy the policy engine actually consults,
  and the tests it cites must exist.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.CapabilityLedger
  alias PrismaticOsintSocialMedia.CapabilityTaxonomy

  test "the ledger parses" do
    assert {:ok, %{"capabilities" => caps}} = CapabilityLedger.load()
    assert is_list(caps) and caps != []
  end

  test "an entry without an id, or not an object, is a malformed ledger, never skipped" do
    good = %{"id" => "social.observe.public"}
    assert {:ok, [^good]} = CapabilityLedger.validate_entries([good])

    for {bad, index} <- [
          {[good, %{"owner" => "renamed id key"}], 1},
          {[%{"id" => ""}], 0},
          {[%{"id" => "   "}], 0},
          {[%{"id" => 42}], 0},
          {[good, "not an object"], 1},
          {[nil], 0}
        ] do
      assert {:error, {:malformed_ledger, {:entry, ^index}}} =
               CapabilityLedger.validate_entries(bad)
    end
  end

  test "taxonomy capabilities the ledger does not record are reported, not hidden" do
    assert {:ok, untracked} = CapabilityLedger.untracked_capabilities()
    {:ok, caps} = CapabilityLedger.capabilities()
    ledger_ids = Enum.map(caps, & &1["id"])

    assert Enum.sort(untracked ++ ledger_ids) ==
             Enum.sort(Enum.uniq(CapabilityTaxonomy.all() ++ ledger_ids))

    assert Enum.all?(untracked, &(&1 not in ledger_ids))
  end

  test "every ledger capability is known to the taxonomy" do
    assert {:ok, unknown} = CapabilityLedger.unknown_capabilities()

    assert unknown == [],
           "ledger lists capabilities the taxonomy does not recognise: #{inspect(unknown)}. " <>
             "The taxonomy is what PolicyEngine consults, so drift here means the ledger " <>
             "describes governance that is not applied."
  end

  test "every ledger entry names an owner and a canonical entrypoint" do
    {:ok, caps} = CapabilityLedger.capabilities()

    for cap <- caps do
      assert is_binary(cap["id"]) and cap["id"] != ""
      assert is_binary(cap["owner"]) and cap["owner"] != "", "#{cap["id"]} has no owner"

      assert is_binary(cap["canonical_entrypoint"]) and cap["canonical_entrypoint"] != "",
             "#{cap["id"]} has no canonical_entrypoint"
    end
  end

  test "test files cited by the ledger exist" do
    {:ok, caps} = CapabilityLedger.capabilities()
    app_root = Path.expand(Path.join(__DIR__, "../.."))

    for cap <- caps, path <- Map.get(cap, "tests", []) do
      assert File.exists?(Path.join(app_root, path)),
             "#{cap["id"]} cites a test that does not exist: #{path}"
    end
  end

  test "the ledger asserts no validation verdict of its own" do
    {:ok, caps} = CapabilityLedger.capabilities()

    for cap <- caps, key <- ["range_validation", "live_validation", "status_verified"] do
      refute Map.has_key?(cap, key),
             "#{cap["id"]} carries a self-reported verdict (#{key}). Whether a capability " <>
               "works is established by its tests, not by a string in a data file."
    end
  end

  test "capabilities the ledger marks authorization_required require approval or elevated privilege" do
    {:ok, caps} = CapabilityLedger.capabilities()

    for cap <- caps, cap["authorization_required"] == true do
      meta = CapabilityTaxonomy.get(cap["id"])
      assert meta, "#{cap["id"]} missing from taxonomy"

      assert meta.requires_approval or meta.level != :l1_observe,
             "#{cap["id"]} is marked authorization_required in the ledger but the taxonomy " <>
               "treats it as unprivileged passive observation"
    end
  end

  test "approval-gated capabilities name the signed-grant approval path, and only those" do
    {:ok, caps} = CapabilityLedger.capabilities()

    for cap <- caps do
      if CapabilityTaxonomy.requires_approval?(cap["id"]) do
        # PolicyEngine never lifts the gate on a claimed approval; only a signed
        # approval grant does. The ledger must not describe any other path.
        assert cap["approval"] == "signed_execution_grant",
               "#{cap["id"]} is approval-gated but the ledger does not say how approval is granted"
      else
        refute Map.has_key?(cap, "approval"),
               "#{cap["id"]} claims an approval path it does not need"
      end
    end
  end
end
