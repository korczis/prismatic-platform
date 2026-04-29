# TACH:EXEMPT - Enforcement infrastructure test
# OTEL:EXEMPT - Test fixtures contain intentional silent rescues
defmodule Mix.Tasks.Check.Doctrines.OtelTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Otel

  @moduletag :unit

  @test_lib_dir "apps/prismatic/lib/_otel_test_tmp"

  setup do
    File.mkdir_p!(@test_lib_dir)
    on_exit(fn -> File.rm_rf!(@test_lib_dir) end)
    :ok
  end

  defp write_lib_file(content) do
    path = Path.join(@test_lib_dir, "otel_test_#{:erlang.unique_integer([:positive])}.ex")
    File.write!(path, content)
    path
  end

  describe "SILENT_RESCUE detection" do
    test "flags rescue without Logger" do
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

      assert {:violations, vs} = Otel.check([file], [])
      assert Enum.any?(vs, &(&1.check == "SILENT_RESCUE"))
    end

    test "does not flag rescue with Logger.warning" do
      file =
        write_lib_file("""
        defmodule Foo do
          require Logger
          def bar do
            try do
              risky()
            rescue
              e ->
                Logger.warning("failed: \#{inspect(e)}")
                :error
            end
          end
        end
        """)

      assert Otel.check([file], []) == :ok
    end
  end

  describe "OTEL:NO_LOGGING_OK alias (60+ files in lib/ rely on this)" do
    test "honors # OTEL:NO_LOGGING_OK at file scope" do
      file =
        write_lib_file("""
        # OTEL:NO_LOGGING_OK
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

      result = Otel.check([file], [])

      silent =
        case result do
          :ok -> []
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "SILENT_RESCUE"))
        end

      assert silent == []
    end

    test "honors # OTEL:NO_LOGGING_OK at line scope (within ±3 lines)" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            try do
              risky()
            # OTEL:NO_LOGGING_OK - intentional best-effort cleanup
            rescue
              _ -> :error
            end
          end
        end
        """)

      result = Otel.check([file], [])

      silent =
        case result do
          :ok -> []
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "SILENT_RESCUE"))
        end

      assert silent == []
    end
  end
end
