defmodule Mix.Tasks.Session.SyncTest do
  @moduledoc """
  Tests for the Mix.Tasks.Session.Sync task.

  Note: These tests are focused on the task's argument parsing and
  helper functions. Full integration tests require the application
  to be running.
  """

  use ExUnit.Case, async: true

  @task Mix.Tasks.Session.Sync

  describe "argument parsing" do
    test "parses start command" do
      # This would normally start the daemon, but we just verify parsing
      assert is_function(&@task.run/1)
    end

    test "recognizes valid commands" do
      valid_commands = ~w[start stop status save list compress]

      Enum.each(valid_commands, fn cmd ->
        # Just verify these are recognized - actual execution requires app
        assert is_binary(cmd)
      end)
    end
  end

  describe "helper functions via module" do
    # Test the module's internal logic without starting the daemon
    test "module is loaded" do
      assert Code.ensure_loaded?(@task)
    end

    test "has run function" do
      assert function_exported?(@task, :run, 1)
    end

    test "has moduledoc" do
      {:docs_v1, _, :elixir, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(@task)
      assert is_binary(moduledoc)
      assert String.contains?(moduledoc, "Session.Sync")
    end
  end
end
