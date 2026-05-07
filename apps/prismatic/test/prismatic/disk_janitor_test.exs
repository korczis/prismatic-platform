defmodule Prismatic.DiskJanitorTest do
  use ExUnit.Case, async: true

  alias Prismatic.DiskJanitor

  setup do
    test_dir =
      Path.join(System.tmp_dir!(), "disk_janitor_test_#{:erlang.unique_integer([:positive])}")

    File.mkdir_p!(test_dir)
    File.mkdir_p!(Path.join(test_dir, "apps/my_app"))

    on_exit(fn ->
      File.rm_rf!(test_dir)
    end)

    name = :"janitor_#{:erlang.unique_integer([:positive])}"
    {:ok, root: test_dir, name: name}
  end

  defp start_janitor(root, name) do
    {:ok, pid} = DiskJanitor.start_link(project_root: root, name: name)
    pid
  end

  describe "clean_now/0 via GenServer" do
    test "starts and responds to status", %{root: root, name: name} do
      pid = start_janitor(root, name)

      status = GenServer.call(pid, :status, 5_000)
      assert status.project_root == root
      assert status.total_cleaned == 0

      GenServer.stop(pid)
    end

    test "cleans memory files", %{root: root, name: name} do
      File.write!(Path.join(root, ":memory:_12345"), "")
      File.write!(Path.join(root, ":memory:_67890"), "")
      File.write!(Path.join(root, ":memory:_99999.wal"), "")

      pid = start_janitor(root, name)
      {:ok, details} = GenServer.call(pid, :clean_now, 5_000)

      assert details.memory_files == 3
      refute File.exists?(Path.join(root, ":memory:_12345"))

      GenServer.stop(pid)
    end

    test "cleans crash dumps", %{root: root, name: name} do
      File.write!(Path.join(root, "erl_crash.dump"), "crash data")
      File.write!(Path.join([root, "apps", "my_app", "erl_crash.dump"]), "crash data")

      pid = start_janitor(root, name)
      {:ok, details} = GenServer.call(pid, :clean_now, 5_000)

      assert details.crash_dumps == 2
      refute File.exists?(Path.join(root, "erl_crash.dump"))

      GenServer.stop(pid)
    end

    test "cleans stray beam files in root only", %{root: root, name: name} do
      File.write!(Path.join(root, "Elixir.SomeModule.beam"), "")
      File.write!(Path.join(root, "Elixir.Other.beam"), "")

      pid = start_janitor(root, name)
      {:ok, details} = GenServer.call(pid, :clean_now, 5_000)

      assert details.stray_beams == 2
      refute File.exists?(Path.join(root, "Elixir.SomeModule.beam"))

      GenServer.stop(pid)
    end

    test "cleans cover directories", %{root: root, name: name} do
      cover_root = Path.join(root, "cover")
      cover_app = Path.join([root, "apps", "my_app", "cover"])
      File.mkdir_p!(cover_root)
      File.write!(Path.join(cover_root, "report.html"), "<html>coverage</html>")
      File.mkdir_p!(cover_app)
      File.write!(Path.join(cover_app, "report.html"), "<html>coverage</html>")

      pid = start_janitor(root, name)
      {:ok, details} = GenServer.call(pid, :clean_now, 5_000)

      assert details.cover_dirs == 2
      refute File.dir?(cover_root)
      refute File.dir?(cover_app)

      GenServer.stop(pid)
    end

    test "accumulates total_cleaned across runs", %{root: root, name: name} do
      pid = start_janitor(root, name)

      File.write!(Path.join(root, ":memory:_1"), "")
      {:ok, _} = GenServer.call(pid, :clean_now, 5_000)

      File.write!(Path.join(root, ":memory:_2"), "")
      {:ok, _} = GenServer.call(pid, :clean_now, 5_000)

      status = GenServer.call(pid, :status, 5_000)
      assert status.total_cleaned == 2

      GenServer.stop(pid)
    end

    test "no-op when nothing to clean", %{root: root, name: name} do
      pid = start_janitor(root, name)
      {:ok, details} = GenServer.call(pid, :clean_now, 5_000)

      assert details.total == 0

      GenServer.stop(pid)
    end
  end
end
