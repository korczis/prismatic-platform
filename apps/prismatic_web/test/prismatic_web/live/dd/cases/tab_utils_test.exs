defmodule PrismaticWeb.DD.Cases.Helpers.TabUtilsTest do
  @moduledoc """
  Pure tests for tab-param parsing + status workflow utilities.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Cases.Helpers.TabUtils

  describe "valid_tabs/0 + status_workflow/0" do
    test "valid_tabs is a known atom set" do
      assert TabUtils.valid_tabs() ==
               ~w(overview entities graph readme agents timeline investigations)a
    end

    test "status_workflow is the canonical low → high order" do
      assert TabUtils.status_workflow() == [:draft, :active, :review, :closed]
    end
  end

  describe "parse_tab_param/1" do
    test "known tab strings → matching atom" do
      assert TabUtils.parse_tab_param("overview") == :overview
      assert TabUtils.parse_tab_param("entities") == :entities
      assert TabUtils.parse_tab_param("graph") == :graph
      assert TabUtils.parse_tab_param("readme") == :readme
      assert TabUtils.parse_tab_param("agents") == :agents
      assert TabUtils.parse_tab_param("timeline") == :timeline
      assert TabUtils.parse_tab_param("investigations") == :investigations
    end

    test "non-existing atom string → :overview (rescued)" do
      assert TabUtils.parse_tab_param("totally-not-an-atom-#{System.unique_integer()}") ==
               :overview
    end

    test "atom in @valid_tabs but as string of an existing-but-unrelated atom → :overview" do
      _ = :unrelated_atom_for_test
      assert TabUtils.parse_tab_param("unrelated_atom_for_test") == :overview
    end

    test "non-string input → :overview" do
      assert TabUtils.parse_tab_param(nil) == :overview
      assert TabUtils.parse_tab_param(42) == :overview
    end
  end

  describe "parse_case_status/1" do
    test "known status strings" do
      assert TabUtils.parse_case_status("draft") == :draft
      assert TabUtils.parse_case_status("active") == :active
      assert TabUtils.parse_case_status("review") == :review
      assert TabUtils.parse_case_status("closed") == :closed
    end

    test "anything else → nil" do
      assert TabUtils.parse_case_status("garbage") == nil
      assert TabUtils.parse_case_status(nil) == nil
      assert TabUtils.parse_case_status(:draft) == nil
    end
  end

  describe "next_status/1" do
    test "draft → active → review → closed → nil" do
      assert TabUtils.next_status(:draft) == :active
      assert TabUtils.next_status(:active) == :review
      assert TabUtils.next_status(:review) == :closed
      assert TabUtils.next_status(:closed) == nil
    end

    test "unknown status → nil" do
      assert TabUtils.next_status(:archived) == nil
    end
  end

  describe "status_index/1" do
    test "indexes match @status_workflow position" do
      assert TabUtils.status_index(:draft) == 0
      assert TabUtils.status_index(:active) == 1
      assert TabUtils.status_index(:review) == 2
      assert TabUtils.status_index(:closed) == 3
    end

    test "unknown status defaults to 0" do
      assert TabUtils.status_index(:unknown) == 0
    end
  end

  describe "status_label/1 (delegates to PrismaticDd.Case.status_label/1)" do
    test "returns a binary for canonical statuses" do
      assert is_binary(TabUtils.status_label(:draft))
      assert is_binary(TabUtils.status_label(:active))
      assert is_binary(TabUtils.status_label(:review))
      assert is_binary(TabUtils.status_label(:closed))
    end
  end
end
