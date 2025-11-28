defmodule Credo.Check.Regression.SpawnWithoutLinkTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.SpawnWithoutLink

  @moduletag :regression_check

  describe "spawn/1 detection" do
    test "detects spawn/1 in lib/ code" do
      code = """
      defmodule MyLib do
        def start_worker do
          spawn(fn -> do_work() end)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = SpawnWithoutLink.run(source)

      assert length(issues) == 1
      assert List.first(issues).trigger =~ "spawn"
    end

    test "detects spawn/3 in lib/ code" do
      code = """
      defmodule MyLib do
        def start_worker do
          spawn(Worker, :run, [:arg1, :arg2])
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = SpawnWithoutLink.run(source)

      assert length(issues) == 1
    end
  end

  describe "allowed patterns" do
    test "allows spawn_link/1" do
      code = """
      defmodule MyLib do
        def start_worker do
          spawn_link(fn -> do_work() end)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = SpawnWithoutLink.run(source)

      assert length(issues) == 0
    end

    test "allows spawn_link/3" do
      code = """
      defmodule MyLib do
        def start_worker do
          spawn_link(Worker, :run, [:arg1, :arg2])
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = SpawnWithoutLink.run(source)

      assert length(issues) == 0
    end

    test "allows Task.start_link" do
      code = """
      defmodule MyLib do
        def start_worker do
          Task.start_link(fn -> do_work() end)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = SpawnWithoutLink.run(source)

      assert length(issues) == 0
    end

    test "allows spawn_monitor" do
      code = """
      defmodule MyLib do
        def start_worker do
          spawn_monitor(fn -> do_work() end)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = SpawnWithoutLink.run(source)

      assert length(issues) == 0
    end
  end

  describe "allowed locations" do
    test "ignores spawn in test files when configured" do
      code = """
      defmodule MyLibTest do
        use ExUnit.Case

        test "spawn works" do
          pid = spawn(fn -> :ok end)
          assert is_pid(pid)
        end
      end
      """

      source = create_source_with_path(code, "test/my_lib_test.exs")
      issues = SpawnWithoutLink.run(source, exclude_test_files: true)

      assert length(issues) == 0
    end

    test "ignores spawn outside lib/ directories" do
      code = """
      defmodule MyScript do
        def run do
          spawn(fn -> :work end)
        end
      end
      """

      source = create_source_with_path(code, "scripts/my_script.ex")
      issues = SpawnWithoutLink.run(source)

      assert length(issues) == 0
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyLib do
        def start, do: spawn(fn -> :work end)
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      [issue] = SpawnWithoutLink.run(source)

      assert issue.message =~ "spawn"
      assert issue.message =~ "link"
    end
  end
end
