defmodule Prismatic.Supervisors.OSINTSupervisorSourcesStatusTest do
  # async: false — the test suspends the shared SourcesInitializer process.
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.SourcesInitializer
  alias Prismatic.Supervisors.OSINTSupervisor

  # Regression: sources_status/0 guarded a GenServer.call with a bare `rescue`, which never
  # sees the exit a call raises when the server is missing or does not answer, so the
  # caller crashed instead of getting {:error, _}.
  test "an initializer that does not answer is an error, not a crash" do
    case Process.whereis(SourcesInitializer) do
      nil ->
        assert {:error, {:sources_initializer_unavailable, _}} = OSINTSupervisor.sources_status()

      pid ->
        :sys.suspend(pid)

        try do
          assert {:error, {:sources_initializer_unavailable, {:timeout, _}}} =
                   OSINTSupervisor.sources_status()
        after
          :sys.resume(pid)
        end
    end
  end
end
