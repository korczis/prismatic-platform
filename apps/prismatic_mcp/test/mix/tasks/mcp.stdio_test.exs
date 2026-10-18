defmodule Mix.Tasks.Mcp.StdioTest do
  @moduledoc """
  Smoke tests for `mix mcp.stdio` task.

  This task launches an MCP stdio child server. ParentWatchdog is wired
  in B6 so the child self-terminates if parent BEAM disappears.
  """

  use ExUnit.Case, async: true

  test "task module loads and exposes run/1 callback" do
    assert Code.ensure_loaded?(Mix.Tasks.Mcp.Stdio)
    assert function_exported?(Mix.Tasks.Mcp.Stdio, :run, 1)
  end

  test "task module declares Mix.Task behaviour" do
    behaviours =
      :attributes
      |> Mix.Tasks.Mcp.Stdio.__info__()
      |> Keyword.get_values(:behaviour)
      |> List.flatten()

    assert Mix.Task in behaviours
  end
end

defmodule Mix.Tasks.Mcp.StdioLoggerTest do
  @moduledoc """
  Regression tests for the stdout guard of `mix mcp.stdio`: stdout is the JSON-RPC
  channel, so the `:default` logger handler must write to stderr, and must still do so
  after `app.start` restarts Logger (2026-10-12: boot logs on stdout prefixed the
  `initialize` response with an ANSI reset and every client timed out).
  """

  # Swaps the global `:default` logger handler.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Mcp.Stdio

  setup do
    original = :logger.get_handler_config(:default)
    env = Application.fetch_env(:logger, :default_handler)

    # The state `mix mcp.stdio` starts from: a stdout handler. Level :none keeps it silent.
    _ = :logger.remove_handler(:default)

    :ok =
      :logger.add_handler(:default, :logger_std_h, %{
        level: :none,
        config: %{type: :standard_io},
        formatter: Logger.default_formatter()
      })

    on_exit(fn ->
      _ = :logger.remove_handler(:default)

      with {:ok, handler} <- original do
        :ok = :logger.add_handler(:default, handler.module, handler)
      end

      case env do
        {:ok, value} -> Application.put_env(:logger, :default_handler, value)
        :error -> Application.delete_env(:logger, :default_handler)
      end
    end)

    {:ok, handler} = :logger.get_handler_config(:default)
    %{handler: handler}
  end

  test "moves the live :default handler to stderr and keeps its formatter", %{handler: before} do
    assert :ok = Stdio.redirect_logger_to_stderr()

    assert {:ok, %{config: %{type: :standard_error}} = handler} =
             :logger.get_handler_config(:default)

    assert handler.formatter == before.formatter
    assert handler.level == before.level
  end

  test "writes the stderr type into the env that a Logger restart reads" do
    assert :ok = Stdio.redirect_logger_to_stderr()

    handler_env = Application.fetch_env!(:logger, :default_handler)
    assert Keyword.fetch!(handler_env, :config)[:type] == :standard_error
  end

  test "is idempotent" do
    assert :ok = Stdio.redirect_logger_to_stderr()
    assert :ok = Stdio.redirect_logger_to_stderr()

    assert {:ok, %{config: %{type: :standard_error}}} = :logger.get_handler_config(:default)
  end

  test "leaves a disabled default handler disabled" do
    Application.put_env(:logger, :default_handler, false)

    assert :ok = Stdio.redirect_logger_to_stderr()
    assert Application.fetch_env!(:logger, :default_handler) == false
  end
end
