defmodule Credo.Check.Regression.TaskAsyncWithoutAwaitTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.TaskAsyncWithoutAwait

  @moduletag :regression_check

  describe "Task.async detection" do
    test "detects Task.async without any await in file" do
      code = """
      defmodule MyLib do
        def process(items) do
          Task.async(fn -> expensive_computation(items) end)
          :ok
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = TaskAsyncWithoutAwait.run(source)

      assert length(issues) == 1
      assert List.first(issues).trigger == "Task.async"
    end

    test "allows Task.async when Task.await is present" do
      code = """
      defmodule MyLib do
        def process(items) do
          task = Task.async(fn -> expensive_computation(items) end)
          Task.await(task, 30_000)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = TaskAsyncWithoutAwait.run(source)

      assert length(issues) == 0
    end

    test "allows Task.async when Task.yield is present" do
      code = """
      defmodule MyLib do
        def process(items) do
          task = Task.async(fn -> expensive_computation(items) end)
          case Task.yield(task, 5000) do
            {:ok, result} -> result
            nil -> Task.shutdown(task)
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = TaskAsyncWithoutAwait.run(source)

      assert length(issues) == 0
    end

    test "allows Task.async when Task.await_many is present" do
      code = """
      defmodule MyLib do
        def process(items) do
          tasks = Enum.map(items, fn item ->
            Task.async(fn -> process_item(item) end)
          end)
          Task.await_many(tasks, 30_000)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = TaskAsyncWithoutAwait.run(source)

      assert length(issues) == 0
    end
  end

  describe "related patterns" do
    test "does NOT flag Task.async_stream (different pattern)" do
      code = """
      defmodule MyLib do
        def process(items) do
          items
          |> Task.async_stream(&process_item/1)
          |> Enum.to_list()
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = TaskAsyncWithoutAwait.run(source)

      assert length(issues) == 0
    end

    test "does NOT flag Task.Supervisor.async (supervised)" do
      code = """
      defmodule MyLib do
        def process(items) do
          Task.Supervisor.async(MyApp.TaskSupervisor, fn ->
            expensive_computation(items)
          end)
          :ok
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = TaskAsyncWithoutAwait.run(source)

      assert length(issues) == 0
    end
  end

  describe "multiple detections" do
    test "detects multiple Task.async calls without await" do
      code = """
      defmodule MyLib do
        def process(items) do
          Task.async(fn -> step1(items) end)
          Task.async(fn -> step2(items) end)
          :ok
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = TaskAsyncWithoutAwait.run(source)

      assert length(issues) == 2
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyLib do
        def start do
          Task.async(fn -> :work end)
          :ok
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      [issue] = TaskAsyncWithoutAwait.run(source)

      assert issue.message =~ "Task.async"
      assert issue.message =~ "await"
    end
  end
end
