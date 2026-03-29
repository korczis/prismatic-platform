defmodule PrismaticDd.DataroomTest do
  @moduledoc """
  Tests for DD Dataroom facade module.
  TACH: Test coverage for apps/prismatic_dd/lib/prismatic_dd/dataroom.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Dataroom

  describe "facade delegates" do
    test "standard_checklist/0 is accessible via facade" do
      checklist = Dataroom.standard_checklist()
      assert is_list(checklist)
      assert length(checklist) > 0
    end

    test "authorized?/2 is accessible via facade" do
      assert Dataroom.authorized?("admin", "approve_draft")
      refute Dataroom.authorized?("observer", "approve_draft")
    end

    test "guard/2 is accessible via facade" do
      assert :ok = Dataroom.guard("admin", "create_deal")
      assert {:error, :unauthorized} = Dataroom.guard("observer", "create_deal")
    end
  end
end
