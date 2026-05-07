defmodule Prismatic.Observability.FileSinkTest do
  use ExUnit.Case, async: false

  alias Prismatic.Observability.FileSink
  alias Prismatic.Observability.LogEvent

  setup do
    dir = Path.join(System.tmp_dir!(), "prismatic_filesink_test_#{:erlang.unique_integer([:positive])}")
    File.rm_rf!(dir)
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    {:ok, dir: dir}
  end

  test "default_enabled?/1 — dev on, test off, prod off" do
    assert FileSink.default_enabled?(:dev)
    refute FileSink.default_enabled?(:test)
    refute FileSink.default_enabled?(:prod)
  end

  test "writes a timestamped log file when enabled", %{dir: dir} do
    name = :"file_sink_test_#{System.unique_integer([:positive])}"
    {:ok, _pid} = GenServer.start_link(FileSink, [enabled: true, dir: dir, env: :test], name: name)

    event = %LogEvent{
      timestamp: DateTime.utc_now(),
      level: :info,
      message: "hello world",
      subsystem: "test",
      pid: "#PID<0.1.2>"
    }

    GenServer.cast(name, :noop)
    send(name, {:write, event})
    Process.sleep(150)

    files = File.ls!(dir)
    assert files != []
    [file] = files
    assert file =~ ~r/^\d{4}-\d{2}-\d{2}T.*\.log$/

    contents = File.read!(Path.join(dir, file))
    assert contents =~ "INFO"
    assert contents =~ "hello world"
    assert contents =~ "[test]"

    GenServer.stop(name)
  end

  test "directory is created if missing", %{dir: dir} do
    nested = Path.join(dir, "nested/sub")
    refute File.exists?(nested)

    name = :"file_sink_mkdir_#{System.unique_integer([:positive])}"
    {:ok, _pid} = GenServer.start_link(FileSink, [enabled: true, dir: nested, env: :test], name: name)
    assert File.exists?(nested)

    GenServer.stop(name)
  end
end
