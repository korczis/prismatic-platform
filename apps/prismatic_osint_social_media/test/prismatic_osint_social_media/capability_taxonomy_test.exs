defmodule PrismaticOsintSocialMedia.CapabilityTaxonomyTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSocialMedia.CapabilityTaxonomy

  @levels [
    :l0_discover,
    :l1_observe,
    :l2_collect,
    :l3_analyze,
    :l4_simulate,
    :l5_draft_action,
    :l6_human_approved_execution,
    :l7_controlled_automated_execution,
    :l8_adversarial_authorized_testing
  ]

  test "taxonomic classification and approval flags" do
    assert CapabilityTaxonomy.valid?("social.observe.public") == true
    assert CapabilityTaxonomy.requires_approval?("social.interact.comment") == true
    assert CapabilityTaxonomy.dual_use?("security.bot_defense.assess") == true
    refute CapabilityTaxonomy.requires_approval?("social.observe.public")
    refute CapabilityTaxonomy.dual_use?("social.observe.public")
  end

  test "every entry is well-formed" do
    assert CapabilityTaxonomy.all() != []

    for cap <- CapabilityTaxonomy.all() do
      entry = CapabilityTaxonomy.get(cap)

      assert entry.level in @levels, cap
      assert is_binary(entry.description) and entry.description != "", cap
      assert is_boolean(entry.requires_approval), cap
      assert is_boolean(entry.dual_use), cap
      assert CapabilityTaxonomy.valid?(cap)
      assert CapabilityTaxonomy.requires_approval?(cap) == entry.requires_approval
      assert CapabilityTaxonomy.dual_use?(cap) == entry.dual_use
    end
  end

  test "only the synthetic-fixture capabilities are dual-use without approval" do
    unapproved_dual_use =
      for cap <- CapabilityTaxonomy.all(),
          CapabilityTaxonomy.dual_use?(cap),
          not CapabilityTaxonomy.requires_approval?(cap),
          do: cap

    # Both run only against synthetic fixtures / an owned testbed; adding any
    # other dual-use capability without approval must be a deliberate change here.
    assert Enum.sort(unapproved_dual_use) ==
             ["research.adversarial.simulate", "security.content_moderation.assess"]
  end

  test "atom and string lookups agree" do
    assert CapabilityTaxonomy.get(:"social.observe.public") ==
             CapabilityTaxonomy.get("social.observe.public")
  end

  test "unknown or malformed capabilities are invalid and treated fail-closed" do
    for unknown <- ["social.observe.everything", "", :unknown_cap, 42, nil, %{}, ["x"]] do
      refute CapabilityTaxonomy.valid?(unknown), inspect(unknown)
      assert CapabilityTaxonomy.get(unknown) == nil
      assert CapabilityTaxonomy.requires_approval?(unknown), inspect(unknown)
      assert CapabilityTaxonomy.dual_use?(unknown), inspect(unknown)
    end
  end
end
