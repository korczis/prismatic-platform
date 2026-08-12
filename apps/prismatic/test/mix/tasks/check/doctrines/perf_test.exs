# TACH:EXEMPT - Enforcement infrastructure test
# PERF:STRING_CONCAT_OK - Test fixtures contain intentional anti-patterns
# PERF:N_PLUS_ONE_OK - Test fixtures contain intentional anti-patterns
# PERF:UNBOUNDED_OK - Test fixtures contain intentional anti-patterns
# PERF:SYNC_IN_ASYNC_OK - Test fixtures contain intentional anti-patterns
defmodule Mix.Tasks.Check.Doctrines.PerfTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Perf

  @moduletag :unit

  @test_lib_dir "apps/prismatic/lib/_perf_test_tmp"

  setup do
    File.mkdir_p!(@test_lib_dir)
    on_exit(fn -> File.rm_rf!(@test_lib_dir) end)
    :ok
  end

  defp write_lib_file(content) do
    path = Path.join(@test_lib_dir, "perf_test_#{:erlang.unique_integer([:positive])}.ex")
    File.write!(path, content)
    path
  end

  describe "STRING_CONCAT_LOOP detection" do
    test "flags <> in Enum.map" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(items) do
            Enum.map(items, fn x ->
              "prefix" <> x <> "suffix"
            end)
          end
        end
        """)

      assert {:violations, vs} = Perf.check([file], [])
      assert Enum.any?(vs, &(&1.check == "STRING_CONCAT_LOOP"))
    end
  end

  describe "line-scoped marker opt-out" do
    test "honors # PERF:STRING_CONCAT_OK on the violation line" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(items) do
            Enum.map(items, fn x ->
              "prefix" <> x <> "suffix" # PERF:STRING_CONCAT_OK - hot iodata path
            end)
          end
        end
        """)

      result = Perf.check([file], [])

      concat =
        case result do
          :ok -> []
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "STRING_CONCAT_LOOP"))
        end

      assert concat == []
    end

    test "honors # PERF:STRING_CONCAT_LOOP_OK alias" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(items) do
            Enum.map(items, fn x ->
              # PERF:STRING_CONCAT_LOOP_OK - documented exception
              "prefix" <> x <> "suffix"
            end)
          end
        end
        """)

      result = Perf.check([file], [])

      concat =
        case result do
          :ok -> []
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "STRING_CONCAT_LOOP"))
        end

      assert concat == []
    end

    test "marker is line-scoped: distant violation still flagged" do
      file =
        write_lib_file("""
        defmodule Foo do
          def baz(items) do
            Enum.map(items, fn x ->
              "prefix" <> x
            end)
          end

          def far(items) do
            line1 = 1
            line2 = 2
            line3 = 3
            line4 = 4

            Enum.map(items, fn y ->
              "second" <> y
            end)
          end
        end
        """)

      assert {:violations, vs} = Perf.check([file], [])
      concat = Enum.filter(vs, &(&1.check == "STRING_CONCAT_LOOP"))
      assert length(concat) == 2
    end
  end

  describe "SYNC_IN_ASYNC handler scoping" do
    test "flags a GenServer.call inside handle_info" do
      file =
        write_lib_file("""
        defmodule Foo do
          def handle_info(:tick, state) do
            {:ok, _} = GenServer.call(Other, :ask, 5000)
            {:noreply, state}
          end
        end
        """)

      assert {:violations, vs} = Perf.check([file], [])
      assert Enum.any?(vs, &(&1.check == "SYNC_IN_ASYNC"))
    end

    test "a defp after a handler ends the handler's scope" do
      # The scanner reset only on `def `, so every private helper following a
      # handle_info/cast clause was still counted as inside it — including one a
      # task calls precisely so the handler does NOT block.
      file =
        write_lib_file("""
        defmodule Foo do
          def handle_info(:tick, state) do
            parent = self()
            Task.start(fn -> send(parent, {:done, probe()}) end)
            {:noreply, state}
          end

          defp probe do
            GenServer.call(Other, :ask, 5000)
          end
        end
        """)

      result = Perf.check([file], [])

      sync =
        case result do
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "SYNC_IN_ASYNC"))
          _ -> []
        end

      assert sync == [],
             "a GenServer.call in a defp after a handler is not a call in the handler"
    end

    test "a def after a handler still ends the scope" do
      file =
        write_lib_file("""
        defmodule Foo do
          def handle_cast(:go, state) do
            {:noreply, state}
          end

          def ask do
            GenServer.call(Other, :ask, 5000)
          end
        end
        """)

      result = Perf.check([file], [])

      sync =
        case result do
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "SYNC_IN_ASYNC"))
          _ -> []
        end

      assert sync == []
    end
  end
end
