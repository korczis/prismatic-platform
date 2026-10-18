defmodule PrismaticWeb.Mcp.ServerLiveSpawnGuardTest do
  @moduledoc """
  Guards the "test connection" action of `PrismaticWeb.Mcp.ServerLive`.

  The action spawns the selected `.claude/mcp-servers.json` entry directly through a port, so
  it has to refuse entries that would boot this umbrella again, and it has to leave no OS
  process behind once the attempt is over.
  """

  # Why: the tests spawn real OS processes and inspect the ports owned by the test process.
  use ExUnit.Case, async: false

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Mcp.ServerLive

  @moduletag :capture_log

  describe "stdio_spawn_decision/1" do
    test "refuses every form of this umbrella's own MCP server tasks" do
      for {command, args} <- [
            {"mix", ["mcp.stdio"]},
            {"mix", ["mcp.serve"]},
            {"/usr/local/bin/mix", ["mcp.stdio"]},
            {"elixir", ["-S", "mix", "mcp.stdio"]},
            {"iex", ["-S", "mix", "mcp.stdio"]}
          ] do
        assert ServerLive.stdio_spawn_decision(%{command: command, args: args}) ==
                 {:error, :self_spawn_refused},
               "expected #{command} #{Enum.join(args, " ")} to be refused"
      end
    end

    test "refuses mix phx.server, which boots the same nested umbrella" do
      for {command, args} <- [
            {"mix", ["phx.server"]},
            {"elixir", ["-S", "mix", "phx.server"]},
            {"iex", ["-S", "mix", "phx.server"]}
          ] do
        assert ServerLive.stdio_spawn_decision(%{command: command, args: args}) ==
                 {:error, :self_spawn_refused}
      end
    end

    test "accepts a raw string-keyed config entry as well as the server assign" do
      assert ServerLive.stdio_spawn_decision(%{"command" => "mix", "args" => ["mcp.stdio"]}) ==
               {:error, :self_spawn_refused}

      assert ServerLive.stdio_spawn_decision(%{"command" => "npx", "args" => ["-y", "pkg"]}) ==
               :ok
    end

    test "lets external servers through to the spawn path" do
      assert ServerLive.stdio_spawn_decision(%{
               command: "npx",
               args: ["-y", "@modelcontextprotocol/server-filesystem", "."]
             }) == :ok

      # Why: a task name alone is not a self-spawn; the launcher has to be mix.
      assert ServerLive.stdio_spawn_decision(%{command: "npx", args: ["mcp.stdio"]}) == :ok
      assert ServerLive.stdio_spawn_decision(%{command: "npx", args: ["phx.server"]}) == :ok
    end

    # Why: such an entry used to pass the decision and then raise KeyError in the spawn
    # path, crashing the LiveView instead of reporting the failure.
    test "reports an entry without a usable command" do
      assert ServerLive.stdio_spawn_decision(%{command: nil, args: []}) ==
               {:error, :missing_command}

      assert ServerLive.stdio_spawn_decision(%{command: "", args: []}) ==
               {:error, :missing_command}

      assert ServerLive.stdio_spawn_decision(%{command: 42}) == {:error, :missing_command}
      assert ServerLive.stdio_spawn_decision(%{}) == {:error, :missing_command}
    end
  end

  describe "test_connection event" do
    test "refuses a self-spawning entry without opening a port" do
      ports_before = owned_ports()

      {:noreply, socket} =
        ServerLive.handle_event(
          "test_connection",
          %{},
          socket_for(%{command: "mix", args: ["mcp.stdio"]})
        )

      assert Phoenix.Flash.get(socket.assigns.flash, :error) =~ "refusing to spawn"
      assert Phoenix.Flash.get(socket.assigns.flash, :info) == nil
      assert owned_ports() == ports_before
      {:messages, messages} = Process.info(self(), :messages)
      refute Enum.any?(messages, &match?({port, _message} when is_port(port), &1))
    end

    test "refuses mix phx.server without opening a port" do
      ports_before = owned_ports()

      {:noreply, socket} =
        ServerLive.handle_event(
          "test_connection",
          %{},
          socket_for(%{command: "mix", args: ["phx.server"]})
        )

      assert Phoenix.Flash.get(socket.assigns.flash, :error) =~ "refusing to spawn"
      assert owned_ports() == ports_before
    end

    # Positive control: the guard is not what makes the tests above pass. A harmless
    # executable reaches the spawn path, answers, and is cleaned up.
    test "spawns a harmless entry, reports success and leaves no port behind" do
      ports_before = owned_ports()

      # Why: the child stays alive after answering, so the reply always precedes its exit
      # and the cleanup has a live process to terminate. `exec` keeps it a single process.
      {:noreply, socket} =
        ServerLive.handle_event(
          "test_connection",
          %{},
          socket_for(%{command: "sh", args: ["-c", "echo ready; exec sleep 30"]})
        )

      flash = socket.assigns.flash
      refute (Phoenix.Flash.get(flash, :error) || "") =~ "refusing to spawn"
      assert Phoenix.Flash.get(flash, :info) =~ "STDIO connection test successful"
      assert owned_ports() == ports_before
      {:messages, messages} = Process.info(self(), :messages)
      refute Enum.any?(messages, &match?({port, _message} when is_port(port), &1))
    end

    test "an entry without a command is flashed, not crashed on, and opens no port" do
      ports_before = owned_ports()

      for server <- [%{command: nil}, %{command: ""}] do
        {:noreply, socket} =
          ServerLive.handle_event("test_connection", %{}, socket_for(server))

        assert Phoenix.Flash.get(socket.assigns.flash, :error) =~ "no command configured"
      end

      assert owned_ports() == ports_before
    end

    # Why: malformed env is not a list of pairs, so building the port options raises inside
    # the spawn path; that must surface as a flash, not as a crashed LiveView.
    test "a malformed entry is flashed, not crashed on" do
      {:noreply, socket} =
        ServerLive.handle_event(
          "test_connection",
          %{},
          socket_for(%{command: "sh", args: ["-c", "true"], env: :not_enumerable})
        )

      assert Phoenix.Flash.get(socket.assigns.flash, :error) =~ "Connection test failed"
    end

    test "reports a missing executable through the existing error flash" do
      ports_before = owned_ports()

      {:noreply, socket} =
        ServerLive.handle_event(
          "test_connection",
          %{},
          socket_for(%{command: "/nonexistent/prismatic-mcp-spawn-guard", args: []})
        )

      error = Phoenix.Flash.get(socket.assigns.flash, :error)
      assert error =~ "Connection test failed"
      refute error =~ "refusing to spawn"
      assert owned_ports() == ports_before
    end
  end

  describe "close_test_port/1" do
    test "terminates an OS process that ignores its stdin being closed" do
      # Why: `sleep` never reads stdin, so Port.close/1 alone leaves it running. This is the
      # shape of a stdio server that hits the timeout branch.
      port = open_sleep_port()
      {:os_pid, os_pid} = Port.info(port, :os_pid)
      assert os_process_alive?(os_pid)

      assert ServerLive.close_test_port(port) == :ok

      assert Port.info(port) == nil
      assert wait_until_dead(os_pid)
    end

    # Positive control for the test above: closing the port alone does not end the process,
    # so the assertion there really depends on the explicit termination.
    test "a bare Port.close/1 leaves the same process alive" do
      port = open_sleep_port()
      {:os_pid, os_pid} = Port.info(port, :os_pid)
      on_exit(fn -> System.cmd("kill", ["-KILL", to_string(os_pid)], stderr_to_stdout: true) end)

      Port.close(port)

      assert os_process_alive?(os_pid)
    end

    test "is safe on a port that has already closed" do
      port = open_sleep_port()
      assert ServerLive.close_test_port(port) == :ok
      assert ServerLive.close_test_port(port) == :ok
    end
  end

  defp socket_for(overrides) do
    server =
      Map.merge(
        %{name: "spawn-guard-test", type: "stdio", command: nil, args: [], env: %{}},
        overrides
      )

    %Socket{assigns: %{__changed__: %{}, flash: %{}, server: server}}
  end

  defp owned_ports do
    owner = self()

    Port.list()
    |> Enum.filter(&(Port.info(&1, :connected) == {:connected, owner}))
    |> Enum.sort()
  end

  defp open_sleep_port do
    Port.open({:spawn_executable, System.find_executable("sleep")}, [
      {:args, ["30"]},
      :binary,
      :exit_status
    ])
  end

  # Why: `kill -0` still succeeds on a zombie that erl_child_setup has not reaped yet, so a
  # single check right after SIGKILL can see a dying process as alive under load.
  defp wait_until_dead(os_pid, tries \\ 40)
  defp wait_until_dead(_os_pid, 0), do: false

  defp wait_until_dead(os_pid, tries) do
    if os_process_alive?(os_pid) do
      receive do
      after
        50 -> :ok
      end

      wait_until_dead(os_pid, tries - 1)
    else
      true
    end
  end

  defp os_process_alive?(os_pid) do
    {_output, status} = System.cmd("kill", ["-0", to_string(os_pid)], stderr_to_stdout: true)
    status == 0
  end
end
