defmodule Credo.Check.Regression.GenServerCallWithoutTimeoutTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.GenServerCallWithoutTimeout

  @moduletag :regression_check

  describe "GenServer.call detection" do
    test "detects GenServer.call/2 without timeout" do
      code = """
      defmodule MyClient do
        def get_state(pid) do
          GenServer.call(pid, :get_state, 5_000)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_client.ex")
      issues = GenServerCallWithoutTimeout.run(source)

      assert length(issues) == 1
      assert List.first(issues).trigger == "GenServer.call"
    end

    test "allows GenServer.call/3 with explicit timeout" do
      code = """
      defmodule MyClient do
        def get_state(pid) do
          GenServer.call(pid, :get_state, 30_000)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_client.ex")
      issues = GenServerCallWithoutTimeout.run(source)

      assert issues == []
    end

    test "allows GenServer.call/3 with :infinity timeout" do
      code = """
      defmodule MyClient do
        def sync_all(pid) do
          GenServer.call(pid, :sync_all, :infinity)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_client.ex")
      issues = GenServerCallWithoutTimeout.run(source)

      assert issues == []
    end

    test "detects multiple GenServer.call/2 calls" do
      code = """
      defmodule MyClient do
        def get_state(pid) do
          GenServer.call(pid, :get_state, 5_000)
        end

        def get_status(pid) do
          GenServer.call(pid, :status, 5_000)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_client.ex")
      issues = GenServerCallWithoutTimeout.run(source)

      assert length(issues) == 2
    end
  end

  describe "allowed locations" do
    test "ignores in test files when configured" do
      code = """
      defmodule MyClientTest do
        use ExUnit.Case

        test "get_state" do
          {:ok, pid} = start_supervised(MyServer)
          assert GenServer.call(pid, :get_state, 5_000) == %{}
        end
      end
      """

      source = create_source_with_path(code, "test/my_client_test.exs")
      issues = GenServerCallWithoutTimeout.run(source, exclude_test_files: true)

      assert issues == []
    end
  end

  describe "related functions" do
    test "does NOT flag GenServer.cast (no timeout needed)" do
      code = """
      defmodule MyClient do
        def update_state(pid, new_state) do
          GenServer.cast(pid, {:update, new_state})
        end
      end
      """

      source = create_source_with_path(code, "lib/my_client.ex")
      issues = GenServerCallWithoutTimeout.run(source)

      assert issues == []
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyClient do
        def get(pid), do: GenServer.call(pid, :get, 5_000)
      end
      """

      source = create_source_with_path(code, "lib/my_client.ex")
      [issue] = GenServerCallWithoutTimeout.run(source)

      assert issue.message =~ "GenServer.call"
      assert issue.message =~ "timeout"
    end
  end
end
