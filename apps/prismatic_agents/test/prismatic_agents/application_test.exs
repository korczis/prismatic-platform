defmodule PrismaticAgents.ApplicationTest do
  use ExUnit.Case, async: false

  alias PrismaticAgents.Application

  test "application is started and supervised" do
    # Verify the application is running
    # (It's already started by the test suite via mix test)
    assert {:error, {:already_started, pid}} = Application.start(:normal, [])
    assert is_pid(pid)
    assert Process.alive?(pid)
  end

  test "application has required children" do
    # Verify critical children are running
    children = Supervisor.which_children(PrismaticAgents.Supervisor)
    assert length(children) > 0

    # Check for key components
    child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)
    assert Registry in child_ids
    assert DynamicSupervisor in child_ids
  end

  test "application module defines start/2 callback" do
    # Verify the Application behaviour is implemented
    assert function_exported?(Application, :start, 2)
  end
end
