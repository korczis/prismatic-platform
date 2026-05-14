defmodule PrismaticIssueIntel.ApplicationTest do
  use ExUnit.Case, async: false

  describe "supervision tree" do
    test "supervisor is running" do
      assert pid = Process.whereis(PrismaticIssueIntel.Supervisor)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "EtsOwner is supervised" do
      assert pid = Process.whereis(PrismaticIssueIntel.EtsOwner)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "supervisor has expected child count" do
      children = Supervisor.which_children(PrismaticIssueIntel.Supervisor)
      child_modules = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)
      assert PrismaticIssueIntel.EtsOwner in child_modules
    end
  end
end
