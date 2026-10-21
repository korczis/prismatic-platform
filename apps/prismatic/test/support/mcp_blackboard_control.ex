defmodule Prismatic.Test.MCPBlackboardControl do
  @moduledoc """
  Stops `Prismatic.MCP.Blackboard` for a test and restores it afterwards, without killing it.

  `Prismatic.MCP.Blackboard` is a `:permanent` child of `Prismatic.MCP.Supervisor`. Killing it
  with `Process.exit(pid, :kill)` has two consequences:

    * the supervisor restarts it at once, usually before the test body runs, so a test that
      means to exercise "Blackboard is down" never sees it down;
    * every kill counts towards the supervisor's restart intensity (3 restarts in 5 seconds by
      default). A handful of kills exits `:prismatic_mcp`, and `:prismatic` with it
      ("Application prismatic exited: shutdown"), which takes down processes such as the OSINT
      RateLimiter for every test that runs later in the same VM.

  `stop_mcp_blackboard!/1` stops it through its owner instead:

    * when `Prismatic.MCP.Supervisor` owns it, `Supervisor.terminate_child/2` stops it (a
      terminated child is not restarted and does not count towards the restart intensity) and
      an `on_exit/1` callback restarts it with `Supervisor.restart_child/2`. That callback also
      asserts that the supervisor is the same process it was before the test and that the
      Blackboard is running again, so a test that brings the application down fails loudly;
    * otherwise (for example when `PrismaticKernel.ProductGate` starts only a noop supervisor
      and the test started its own instance with `start_supervised/1`) `stop_supervised/1`
      stops the test-owned instance.

  It must be called from the test process (a `setup` block or the test body) with the test
  context, and only from an `async: false` module: ExUnit runs synchronous modules after every
  asynchronous one, so no concurrently running test observes the Blackboard missing. A call
  from an `async: true` module fails the test before anything is stopped.
  """

  import ExUnit.Assertions, only: [assert: 2, flunk: 1]
  import ExUnit.Callbacks, only: [on_exit: 1, stop_supervised: 1]

  @supervisor Prismatic.MCP.Supervisor
  @blackboard Prismatic.MCP.Blackboard

  @doc """
  Stops `Prismatic.MCP.Blackboard` and registers its restoration with `on_exit/1`.

  `context` is the ExUnit test context; its `:async` key must be `false`.

  Returns `:ok` once `Process.whereis(Prismatic.MCP.Blackboard)` is `nil`. Fails the test when
  the calling module is `async: true`, when the Blackboard is running but neither
  `Prismatic.MCP.Supervisor` nor the test supervisor owns it, or when it cannot be stopped.
  """
  @spec stop_mcp_blackboard!(map()) :: :ok
  def stop_mcp_blackboard!(context) when is_map(context) do
    case Map.fetch(context, :async) do
      {:ok, false} ->
        :ok

      other ->
        flunk(
          "stop_mcp_blackboard!/1 needs an async: false test module, got :async #{inspect(other)}"
        )
    end

    case blackboard_owner() do
      {:application, supervisor} -> stop_application_child(supervisor)
      :test_supervisor -> stop_test_owned()
    end

    assert Process.whereis(@blackboard) == nil,
           "#{inspect(@blackboard)} is still registered after it was stopped"

    :ok
  end

  @spec blackboard_owner() :: {:application, pid()} | :test_supervisor
  defp blackboard_owner do
    with supervisor when is_pid(supervisor) <- Process.whereis(@supervisor),
         true <- supervises_blackboard?(supervisor) do
      {:application, supervisor}
    else
      _ -> :test_supervisor
    end
  end

  @spec supervises_blackboard?(pid()) :: boolean()
  defp supervises_blackboard?(supervisor) do
    supervisor
    |> Supervisor.which_children()
    |> Enum.any?(&match?({@blackboard, _child, _type, _modules}, &1))
  end

  @spec stop_application_child(pid()) :: :ok
  defp stop_application_child(supervisor) do
    case Supervisor.terminate_child(supervisor, @blackboard) do
      :ok ->
        on_exit(fn -> restore_application_child(supervisor) end)

      {:error, reason} ->
        flunk("Supervisor.terminate_child/2 for #{inspect(@blackboard)}: #{inspect(reason)}")
    end
  end

  @spec restore_application_child(pid()) :: :ok
  defp restore_application_child(supervisor) do
    current = Process.whereis(@supervisor)

    assert current == supervisor,
           "#{inspect(@supervisor)} changed from #{inspect(supervisor)} to #{inspect(current)}"

    case Supervisor.restart_child(supervisor, @blackboard) do
      {:ok, pid} when is_pid(pid) -> :ok
      {:ok, pid, _info} when is_pid(pid) -> :ok
      other -> flunk("Supervisor.restart_child for #{inspect(@blackboard)}: #{inspect(other)}")
    end

    assert is_pid(Process.whereis(@blackboard)),
           "#{inspect(@blackboard)} is not running after Supervisor.restart_child/2"

    :ok
  end

  @spec stop_test_owned() :: :ok
  defp stop_test_owned do
    case Process.whereis(@blackboard) do
      nil ->
        :ok

      pid ->
        case stop_supervised(@blackboard) do
          :ok ->
            :ok

          {:error, :not_found} ->
            flunk("#{inspect(@blackboard)} #{inspect(pid)} has no known owner to stop it")
        end
    end
  end
end
