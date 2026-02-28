defmodule PrismaticCore.Agent.MetadataLoggingTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Agent.Metadata

  setup do
    Metadata.clear()
    :ok
  end

  test "logs only once if the table was missing" do
    require Logger
    Logger.configure_backend(:console, metadata: [:test])

    # Remove table if exists
    if :ets.whereis(:agent_metadata) != :undefined do
      :ets.delete(:agent_metadata)
    end

    # Clear the warning flag to allow a fresh test
    Process.delete(:prismatic_agent_metadata_warning_logged)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert Metadata.ensure_table!() == :ok
      end)

    assert log =~ "Created ETS table :agent_metadata"
    # Second call should not log again
    log2 =
      ExUnit.CaptureLog.capture_log(fn ->
        assert Metadata.ensure_table!() == :ok
      end)

    refute log2 =~ "Created ETS table :agent_metadata"
  end
end
