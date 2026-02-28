defmodule Prismatic.UniversalCase do
  @moduledoc """
  Universal test case providing common setup, assertions, and utilities
  for all Prismatic test modules.

  ## Usage

      use Prismatic.UniversalCase

      test "example test" do
        # Access to all universal helpers
        assert_eventually(fn -> check_condition() end)
      end

  ## Features

  - Universal test setup with automatic cleanup
  - Advanced assertions for async operations
  - Data generators for all domains
  - Mock framework integration
  - Performance testing utilities
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import Prismatic.UniversalCase.Assertions
      import Prismatic.UniversalCase.Generators
      import Prismatic.UniversalCase.Mocks

      alias Prismatic.UniversalCase.Fixtures
    end
  end

  setup tags do
    # Universal setup - isolated process dictionary
    test_id = generate_test_id()

    # Setup test isolation
    setup_test_isolation(test_id, tags)

    on_exit(fn -> cleanup_test_artifacts(test_id) end)

    {:ok, test_id: test_id, test_domain: Map.get(tags, :domain, :test)}
  end

  defp generate_test_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp setup_test_isolation(test_id, tags) do
    # Create isolated ETS tables for test
    if Map.get(tags, :ets_isolation, true) do
      ets_table = :"test_#{test_id}_data"
      :ets.new(ets_table, [:set, :public, :named_table])
      Process.put(:test_ets_table, ets_table)
    end

    # Setup test-specific logging
    if Map.get(tags, :capture_log, false) do
      ExUnit.CaptureLog.capture_log(fn -> :ok end)
    end
  end

  defp cleanup_test_artifacts(test_id) do
    # Clean ETS tables created during test
    case Process.get(:test_ets_table) do
      nil -> :ok
      table ->
        if :ets.whereis(table) != :undefined do
          :ets.delete(table)
        end
    end

    # Clean temporary files
    temp_dir = "/tmp/prismatic_test_#{test_id}"
    if File.exists?(temp_dir) do
      File.rm_rf!(temp_dir)
    end

    # Reset any global state
    :ok
  end
end
