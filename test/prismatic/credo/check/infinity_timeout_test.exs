defmodule Prismatic.Credo.Check.InfinityTimeoutTest do
  use ExUnit.Case, async: true

  alias Prismatic.Credo.Check.InfinityTimeout

  defp source_file(code) do
    """
    defmodule TestModule do
      #{code}
    end
    """
    |> to_source_file()
  end

  defp to_source_file(code) do
    code
    |> Credo.SourceFile.parse("lib/test_module.ex", "test_module")
  end

  describe "GenServer.call with :infinity" do
    test "detects GenServer.call/3 with :infinity timeout" do
      code = """
      def test(server) do
        GenServer.call(server, :get_state, :infinity)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert length(issues) == 1
      issue = hd(issues)
      assert issue.message =~ ":infinity timeout"
      assert issue.message =~ "GenServer.call/3"
    end

    test "ignores GenServer.call/2 without timeout (handled by other check)" do
      code = """
      def test(server) do
        GenServer.call(server, :get_state, 5_000)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert issues == []
    end

    test "ignores GenServer.call/3 with numeric timeout" do
      code = """
      def test(server) do
        GenServer.call(server, :get_state, 5_000)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert issues == []
    end

    test "detects GenServer.multi_call/4 with :infinity" do
      code = """
      def test(nodes, name) do
        GenServer.multi_call(nodes, name, :message, :infinity)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "GenServer.multi_call/4"
    end
  end

  describe "Task functions with :infinity" do
    test "detects Task.await/2 with :infinity" do
      code = """
      def test do
        task = Task.async(fn -> :work end)
        Task.await(task, :infinity)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "Task.await/2"
    end

    test "detects Task.await_many/2 with :infinity" do
      code = """
      def test(tasks) do
        Task.await_many(tasks, :infinity)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "Task.await_many/2"
    end

    test "detects Task.yield/2 with :infinity" do
      code = """
      def test(task) do
        Task.yield(task, :infinity)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "Task.yield/2"
    end

    test "ignores Task.await/2 with numeric timeout" do
      code = """
      def test(task) do
        Task.await(task, 30_000)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert issues == []
    end
  end

  describe "configuration" do
    test "respects exclude_paths" do
      code = """
      def test(server) do
        GenServer.call(server, :msg, :infinity)
      end
      """

      source = code |> Credo.SourceFile.parse("test/support/helpers.ex", "helpers")

      issues = InfinityTimeout.run(source, exclude_paths: ["test/"])

      assert issues == []
    end

    test "can disable GenServer checks" do
      code = """
      def test(server) do
        GenServer.call(server, :msg, :infinity)
      end
      """

      issues = InfinityTimeout.run(source_file(code), check_gen_server: false)

      assert issues == []
    end

    test "can disable Task checks" do
      code = """
      def test(task) do
        Task.await(task, :infinity)
      end
      """

      issues = InfinityTimeout.run(source_file(code), check_tasks: false)

      assert issues == []
    end
  end

  describe "multiple violations" do
    test "detects multiple :infinity timeouts in same module" do
      code = """
      def func1(server) do
        GenServer.call(server, :msg1, :infinity)
      end

      def func2(task) do
        Task.await(task, :infinity)
      end

      def func3(server) do
        GenServer.call(server, :msg2, :infinity)
      end
      """

      issues = InfinityTimeout.run(source_file(code), [])

      assert length(issues) == 3
    end
  end
end
