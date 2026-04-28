# TACH:EXEMPT - Enforcement infrastructure test
# ZERO:EXEMPT - Test fixtures contain intentional ZERO anti-patterns
defmodule Mix.Tasks.Check.Doctrines.ZeroTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.{Helpers, Zero}

  @moduletag :unit

  @test_lib_dir "apps/prismatic/lib/_zero_test_tmp"

  setup do
    File.mkdir_p!(@test_lib_dir)
    on_exit(fn -> File.rm_rf!(@test_lib_dir) end)
    :ok
  end

  defp write_lib_file(content) do
    path = Path.join(@test_lib_dir, "zero_test_#{:erlang.unique_integer([:positive])}.ex")
    File.write!(path, content)
    path
  end

  describe "BARE_RESCUE detection" do
    test "flags bare rescue _ ->" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            try do
              risky()
            rescue
              _ -> :error
            end
          end
        end
        """)

      assert {:violations, vs} = Zero.check([file], [])
      assert Enum.any?(vs, &(&1.check == "BARE_RESCUE"))
    end

    test "does not flag typed rescue e in [SpecificError] ->" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            try do
              risky()
            rescue
              e in [ArgumentError] -> {:error, e}
            end
          end
        end
        """)

      assert Zero.check([file], []) == :ok
    end

    test "does not flag typed rescue _e in Module.Name -> (no brackets)" do
      file =
        write_lib_file("""
        defmodule Foo do
          def call(conn, opts) do
            try do
              Plug.Parsers.call(conn, opts)
            rescue
              _e in Plug.Parsers.ParseError ->
                conn |> halt()
            end
          end
        end
        """)

      assert Zero.check([file], []) == :ok
    end

    test "does not flag typed rescue _e in SingleException ->" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            try do
              risky()
            rescue
              _e in ArgumentError -> :ok
            end
          end
        end
        """)

      assert Zero.check([file], []) == :ok
    end
  end

  describe "line-scoped marker opt-out" do
    test "honors # ZERO:BARE_RESCUE_OK on the violation line" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            try do
              risky()
            rescue
              _ -> :error # ZERO:BARE_RESCUE_OK
            end
          end
        end
        """)

      assert Zero.check([file], []) == :ok
    end

    test "honors # ZERO:BARE_RESCUE_OK within 3 preceding lines" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            try do
              risky()
            # ZERO:BARE_RESCUE_OK - defensive boundary, intentional
            rescue
              _ -> :error
            end
          end
        end
        """)

      assert Zero.check([file], []) == :ok
    end

    test "does not honor marker more than 3 lines above the violation" do
      file =
        write_lib_file("""
        defmodule Foo do
          # ZERO:BARE_RESCUE_OK
          def bar do
            try do
              risky()
              another_call()
              third_call()
              fourth_call()
            rescue
              _ -> :error
            end
          end
        end
        """)

      assert {:violations, vs} = Zero.check([file], [])
      assert Enum.any?(vs, &(&1.check == "BARE_RESCUE"))
    end

    test "marker is per-check: BARE_RESCUE_OK does not silence BARE_RAISE" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            # ZERO:BARE_RESCUE_OK
            raise "oops"
          end
        end
        """)

      assert {:violations, vs} = Zero.check([file], [])
      assert Enum.any?(vs, &(&1.check == "BARE_RAISE"))
    end

    test "honors # ZERO:RESCUE_OK alias for BARE_RESCUE" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            try do
              risky()
            # ZERO:RESCUE_OK - documented defensive boundary
            rescue
              _ -> :error
            end
          end
        end
        """)

      assert Zero.check([file], []) == :ok
    end

    test "honors # ZERO:STRING_TO_ATOM_OK alias for TO_ATOM" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(x) do
            # ZERO:STRING_TO_ATOM_OK - allowlisted by caller
            String.to_atom(x)
          end
        end
        """)

      result = Zero.check([file], [])

      to_atom_violations =
        case result do
          :ok -> []
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "STRING_TO_ATOM"))
        end

      assert to_atom_violations == []
    end

    test "honors # ZERO:BARE_RAISE_OK on its own check" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            # ZERO:BARE_RAISE_OK - documented signalling raise
            raise "oops"
          end
        end
        """)

      result = Zero.check([file], [])

      bare_raise =
        case result do
          :ok -> []
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "BARE_RAISE"))
        end

      assert bare_raise == []
    end
  end

  describe "Helpers.line_scoped_skip?/3" do
    test "true when marker is on the violation line" do
      lines = ["one", "rescue _ -> :ok # ZERO:BARE_RESCUE_OK"]
      assert Helpers.line_scoped_skip?(lines, 2, "# ZERO:BARE_RESCUE_OK")
    end

    test "true when marker is up to 3 lines before" do
      lines = ["# ZERO:BARE_RESCUE_OK", "a", "b", "rescue _ -> :ok"]
      assert Helpers.line_scoped_skip?(lines, 4, "# ZERO:BARE_RESCUE_OK")
    end

    test "false when marker is 4 lines before" do
      lines = ["# ZERO:BARE_RESCUE_OK", "a", "b", "c", "rescue _ -> :ok"]
      refute Helpers.line_scoped_skip?(lines, 5, "# ZERO:BARE_RESCUE_OK")
    end

    test "false when no marker present" do
      lines = ["a", "b", "rescue _ -> :ok"]
      refute Helpers.line_scoped_skip?(lines, 3, "# ZERO:BARE_RESCUE_OK")
    end

    test "false on invalid line number (zero)" do
      refute Helpers.line_scoped_skip?(["a"], 0, "# X")
    end
  end
end
