defmodule Prismatic.MCP.ServerManagerGuardsTest do
  @moduledoc """
  Guards on `Prismatic.MCP.ServerManager.start_server/1`.

  Two holes were left open after the 2026-10-06 runaway `mix mcp.stdio` process tree:

    * `self_spawn?/1` was a denylist of two task names, so `mix mcp.daemon`,
      `mix phx.server`, `mix run` and any shell wrapper around them still booted this
      umbrella from inside itself.
    * a second `start_server/1` for a running server opened another port and overwrote
      the tracked pid/os_pid, leaving the first OS process untracked and unreapable.

  async: false — the tests write to the shared `:mcp_servers` ETS table and spawn OS
  processes through the application's ServerManager singleton, which is used as it
  runs and is never started or stopped here.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.ServerManager

  @table :mcp_servers

  describe "self_spawn?/1 refuses every mix launch" do
    test "mix as the command, whatever the task" do
      assert ServerManager.self_spawn?(%{"command" => "mix", "args" => ["phx.server"]})
      assert ServerManager.self_spawn?(%{"command" => "mix", "args" => ["run"]})
      assert ServerManager.self_spawn?(%{"command" => "mix", "args" => ["mcp.daemon", "start"]})
      assert ServerManager.self_spawn?(%{"command" => "mix", "args" => ["mcp.autoboot"]})
      assert ServerManager.self_spawn?(%{"command" => "mix", "args" => ["mcp.stdio"]})
      assert ServerManager.self_spawn?(%{"command" => "/usr/local/bin/mix", "args" => ["run"]})
      # Why: bare `mix` runs the default task, which still compiles the umbrella.
      assert ServerManager.self_spawn?(%{"command" => "mix"})
    end

    test "elixir and iex running mix through -S" do
      assert ServerManager.self_spawn?(%{
               "command" => "elixir",
               "args" => ["-S", "mix", "phx.server"]
             })

      assert ServerManager.self_spawn?(%{"command" => "iex", "args" => ["-S", "mix"]})

      assert ServerManager.self_spawn?(%{
               "command" => "/opt/elixir/bin/iex",
               "args" => ["-S", "/opt/elixir/bin/mix"]
             })
    end

    test "shell and launcher wrappers hiding the invocation in their arguments" do
      assert ServerManager.self_spawn?(%{
               "command" => "sh",
               "args" => ["-c", "cd x && mix mcp.stdio"]
             })

      assert ServerManager.self_spawn?(%{"command" => "bash", "args" => ["-lc", "mix run"]})

      # Why: other launchers hide the same invocation (`nohup mix ...`, `asdf exec mix ...`).
      for {command, args} <- [
            {"nohup", ["mix", "phx.server"]},
            {"timeout", ["600", "mix", "run"]},
            {"asdf", ["exec", "mix", "mcp.stdio"]},
            {"direnv", ["exec", ".", "iex", "-S", "mix"]},
            {"nice", ["-n", "10", "elixir", "-S", "mix", "run"]},
            {"dash", ["-c", "mix run"]}
          ] do
        assert ServerManager.self_spawn?(%{"command" => command, "args" => args}),
               "expected #{command} #{Enum.join(args, " ")} to be refused"
      end

      refute ServerManager.self_spawn?(%{"command" => "nohup", "args" => ["npx", "-y", "foo"]})

      refute ServerManager.self_spawn?(%{
               "command" => "timeout",
               "args" => ["60", "node", "s.js"]
             })

      # Why: a launcher followed directly by a shell terminator, or quoted, still runs.
      for script <- ["cd x && mix; true", "(mix)", "mix|tee log", "mix&", "'mix' run"] do
        assert ServerManager.self_spawn?(%{"command" => "sh", "args" => ["-c", script]}),
               "expected sh -c #{inspect(script)} to be refused"
      end

      assert ServerManager.self_spawn?(%{
               "command" => "env",
               "args" => ["MIX_ENV=dev", "mix", "mcp.stdio"]
             })

      assert ServerManager.self_spawn?(%{
               "command" => "/bin/zsh",
               "args" => ["-c", "(iex -S mix)"]
             })

      assert ServerManager.self_spawn?(%{
               "command" => "sh",
               "args" => ["-c", "true;elixir -S mix run"]
             })

      assert ServerManager.self_spawn?(%{
               "command" => "sh",
               "args" => ["-c", "exec /usr/local/bin/mix phx.server"]
             })

      assert ServerManager.self_spawn?(%{"command" => "just", "args" => ["run", "mix"]})
    end

    test "known limit: a recipe name does not reveal what it runs" do
      # Why: `just serve` runs `mix phx.server` here, but only the justfile says so —
      # nothing in the config names mix, iex or elixir. Static inspection of the
      # config cannot see through that indirection, so this is asserted as the
      # documented boundary of the guard rather than left as an unstated gap.
      refute ServerManager.self_spawn?(%{"command" => "just", "args" => ["serve"]})
    end
  end

  describe "self_spawn?/1 leaves foreign servers alone" do
    test "ordinary external MCP launchers" do
      refute ServerManager.self_spawn?(%{
               "command" => "npx",
               "args" => ["-y", "@modelcontextprotocol/server-github"]
             })

      refute ServerManager.self_spawn?(%{"command" => "node", "args" => ["server.js"]})
      refute ServerManager.self_spawn?(%{"command" => "python", "args" => ["-m", "mcp"]})
      refute ServerManager.self_spawn?(%{"command" => "sh", "args" => ["-c", "npx -y foo"]})
      refute ServerManager.self_spawn?(%{"command" => "elixir", "args" => ["script.exs"]})
    end

    test "word boundary: mix inside a longer word is not an invocation" do
      refute ServerManager.self_spawn?(%{"command" => "sh", "args" => ["-c", "mixer"]})
      refute ServerManager.self_spawn?(%{"command" => "bash", "args" => ["-c", "npx remix"]})
      refute ServerManager.self_spawn?(%{"command" => "env", "args" => ["A=1", "mixer", "x"]})
      # Why: only the wrapper launchers have their arguments scanned; a foreign
      # command that merely takes "mix" as an argument is not a mix launch.
      refute ServerManager.self_spawn?(%{"command" => "npx", "args" => ["-y", "mix"]})
    end

    test "configs without a usable command or args" do
      refute ServerManager.self_spawn?(%{"baseUrl" => "http://localhost:4000"})
      refute ServerManager.self_spawn?(%{})
      refute ServerManager.self_spawn?(%{"command" => nil, "args" => ["mix"]})
      refute ServerManager.self_spawn?(nil)
      refute ServerManager.self_spawn?(%{"command" => "sh", "args" => "mix run"})
      refute ServerManager.self_spawn?(%{"command" => "sh", "args" => [1, :mix, nil]})
    end
  end

  describe "start_server/1 self-spawn refusal for the broadened forms" do
    test "refuses a wrapped mix launch and opens no port" do
      # Why `mix help`: refused by the new rule, not by the old denylist, and harmless if a
      # regressed guard ever lets it spawn (the pure tests above cover the dangerous forms).
      name = insert_stdio_server(%{"command" => "sh", "args" => ["-c", "mix help"]})

      assert ServerManager.start_server(name) == {:error, :self_spawn_refused}

      [{^name, entry}] = :ets.lookup(@table, name)
      assert entry.status == :failed
      assert entry.pid == nil
    end

    test "refuses a mix task outside the old two-name denylist" do
      name = insert_stdio_server(%{"command" => "mix", "args" => ["help"]})

      assert ServerManager.start_server(name) == {:error, :self_spawn_refused}

      [{^name, entry}] = :ets.lookup(@table, name)
      assert entry.pid == nil
    end
  end

  describe "start_server/1 already-running guard" do
    test "a second start is refused and the tracked port is not replaced" do
      # Why: cat blocks reading stdin, which the port keeps open, so the child stays
      # alive for as long as the port does — and exits on its own once it is closed.
      name = insert_stdio_server(%{"command" => "cat", "args" => []})

      assert {:ok, port} = ServerManager.start_server(name)
      assert is_port(port)
      assert Port.info(port) != nil

      [{^name, first}] = :ets.lookup(@table, name)
      assert first.pid == port
      assert first.status == :running

      assert ServerManager.start_server(name) == {:error, :already_running}

      [{^name, second}] = :ets.lookup(@table, name)
      assert second.pid == port
      assert second.os_pid == first.os_pid
      # Why: the refusal must not relabel a healthy server as failed.
      assert second.status == :running
      assert Port.info(port) != nil
    end

    test "positive control: after stop_server a new start spawns a fresh port" do
      name = insert_stdio_server(%{"command" => "cat", "args" => []})

      assert {:ok, first_port} = ServerManager.start_server(name)
      assert ServerManager.start_server(name) == {:error, :already_running}

      assert ServerManager.stop_server(name) == :ok
      assert Port.info(first_port) == nil

      assert {:ok, second_port} = ServerManager.start_server(name)
      assert is_port(second_port)
      assert second_port != first_port
      assert Port.info(second_port) != nil

      [{^name, entry}] = :ets.lookup(@table, name)
      assert entry.pid == second_port
    end

    test "a dead tracked port does not block a start" do
      name = insert_stdio_server(%{"command" => "cat", "args" => []})

      dead_port = Port.open({:spawn_executable, System.find_executable("cat")}, [:binary])
      Port.close(dead_port)
      assert Port.info(dead_port) == nil

      [{^name, entry}] = :ets.lookup(@table, name)
      :ets.insert(@table, {name, %{entry | pid: dead_port, status: :running}})

      assert {:ok, port} = ServerManager.start_server(name)
      assert port != dead_port
      assert Port.info(port) != nil
    end

    test "restart_server/1 still replaces a running server" do
      name = insert_stdio_server(%{"command" => "cat", "args" => []})

      assert {:ok, first_port} = ServerManager.start_server(name)
      assert {:ok, second_port} = ServerManager.restart_server(name)

      assert second_port != first_port
      assert Port.info(first_port) == nil
      assert Port.info(second_port) != nil

      [{^name, entry}] = :ets.lookup(@table, name)
      assert entry.pid == second_port
      assert entry.status == :running

      # Why: the restarted server is tracked again, so the guard applies to it too.
      assert ServerManager.start_server(name) == {:error, :already_running}
    end
  end

  defp insert_stdio_server(config) do
    name = "guards-test-#{:erlang.unique_integer([:positive])}"

    :ets.insert(
      @table,
      {name,
       %{
         name: name,
         type: :stdio,
         config: config,
         status: :stopped,
         pid: nil,
         uptime_seconds: 0,
         health_status: :unknown,
         last_health_check: nil,
         restart_count: 0
       }}
    )

    on_exit(fn ->
      # Why: the port is owned by the ServerManager process, so it is closed through
      # the manager; closing it ends cat by EOF on stdin. The reply is ignored — an
      # entry that never started answers {:error, :not_running}.
      if Process.whereis(ServerManager), do: ServerManager.stop_server(name)
      if :ets.whereis(@table) != :undefined, do: :ets.delete(@table, name)
    end)

    name
  end
end
