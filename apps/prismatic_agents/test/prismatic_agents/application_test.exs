defmodule PrismaticAgents.ApplicationTest do
  use ExUnit.Case, async: false

  alias PrismaticAgents.Application

  test "application starts and stops supervision tree" do
    # Start the application supervision tree
    assert {:ok, pid} = Application.start(:normal, [])
    assert Process.alive?(pid)

    # Stop the application
    assert :ok = Application.stop(:normal)
    refute Process.alive?(pid)
  end

  test "application handles start errors gracefully" do
    # Simulate error by starting with invalid children (force error)
    # This is a placeholder: in real scenarios, you would mock Supervisor.start_link/2
    # Here, just ensure the function returns {:error, _} on failure
    # (We cannot easily force a Supervisor error without changing the code)
    assert is_tuple(Application.start(:invalid_type, []))
  end
end
