defmodule PrismaticWeb.Components.CaseBadgesTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.CaseBadges

  describe "status_badge_class/1" do
    test "covers PrismaticDd.Case lifecycle" do
      assert CaseBadges.status_badge_class(:draft) =~ "gray"
      assert CaseBadges.status_badge_class(:active) =~ "blue"
      assert CaseBadges.status_badge_class(:review) =~ "purple"
      assert CaseBadges.status_badge_class(:closed) =~ "emerald"
      assert CaseBadges.status_badge_class(:archived) =~ "gray"
    end

    test "covers Investigations.Case lifecycle" do
      assert CaseBadges.status_badge_class(:initialized) =~ "yellow"
      assert CaseBadges.status_badge_class(:pending) =~ "yellow"
      assert CaseBadges.status_badge_class(:running) =~ "blue"
      assert CaseBadges.status_badge_class(:completed) =~ "green"
      assert CaseBadges.status_badge_class(:failed) =~ "red"
    end

    test "covers string variants for legacy callers" do
      assert CaseBadges.status_badge_class("running") == CaseBadges.status_badge_class(:running)
      assert CaseBadges.status_badge_class("completed") == CaseBadges.status_badge_class(:completed)
      assert CaseBadges.status_badge_class("failed") == CaseBadges.status_badge_class(:failed)
      assert CaseBadges.status_badge_class("timeout") =~ "yellow"
    end

    test "fallback for unknown values" do
      assert CaseBadges.status_badge_class(:unknown_status) =~ "gray"
      assert CaseBadges.status_badge_class(nil) =~ "gray"
      assert CaseBadges.status_badge_class("xyz") =~ "gray"
    end
  end

  describe "priority_badge_class/1" do
    test "covers all priority levels" do
      assert CaseBadges.priority_badge_class(:low) =~ "gray"
      assert CaseBadges.priority_badge_class(:normal) =~ "blue"
      assert CaseBadges.priority_badge_class(:high) =~ "orange"
      assert CaseBadges.priority_badge_class(:urgent) =~ "red"
      assert CaseBadges.priority_badge_class(:critical) =~ "red"
    end

    test "fallback for unknown" do
      assert CaseBadges.priority_badge_class(:other) =~ "gray"
    end
  end

  describe "risk_badge_class/1" do
    test "covers atom risk levels (PrismaticDd.Case)" do
      assert CaseBadges.risk_badge_class(:unknown) =~ "gray"
      assert CaseBadges.risk_badge_class(:minimal) =~ "emerald"
      assert CaseBadges.risk_badge_class(:low) =~ "emerald"
      assert CaseBadges.risk_badge_class(:medium) =~ "yellow"
      assert CaseBadges.risk_badge_class(:high) =~ "orange"
      assert CaseBadges.risk_badge_class(:critical) =~ "red"
    end

    test "covers letter grades A-E (manifest-driven)" do
      assert CaseBadges.risk_badge_class("A") =~ "green"
      assert CaseBadges.risk_badge_class("B") =~ "emerald"
      assert CaseBadges.risk_badge_class("C") =~ "yellow"
      assert CaseBadges.risk_badge_class("D") =~ "orange"
      assert CaseBadges.risk_badge_class("E") =~ "red"
    end

    test "fallback for unknown" do
      assert CaseBadges.risk_badge_class(:undefined) =~ "gray"
      assert CaseBadges.risk_badge_class("Z") =~ "gray"
    end
  end

  describe "regression — same status returns same class regardless of representation" do
    test ":completed and \"completed\" map to same class" do
      assert CaseBadges.status_badge_class(:completed) == CaseBadges.status_badge_class("completed")
    end

    test ":failed and \"failed\" map to same class" do
      assert CaseBadges.status_badge_class(:failed) == CaseBadges.status_badge_class("failed")
    end
  end
end
