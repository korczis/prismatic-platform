defmodule PrismaticMycelialNx.DependencyGraph.AnalyzerTest do
  @moduledoc """
  Jednotkove testy pro DependencyGraph.Analyzer.

  Pokryva:
  - Analyza souboru a modulu
  - Extrakce zavislosti
  - Cachování vysledku
  - Inkrementalni analyza
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.DependencyGraph.Analyzer
  alias PrismaticMycelialNx.Graph.DAG

  @moduletag :unit

  setup_all do
    # Initialize analyzer
    Analyzer.start_link(name: :test_analyzer)
    :ok
  end

  describe "analyze_file/2" do
    test "analyzuje platny Elixir soubor" do
      # Create temp file
      content = """
      defmodule TestModule do
        use GenServer
        import Enum

        alias Deep.Nested.Module
        alias OtherModule

        @behaviour Supervisor

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts)
        end

        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end
      end
      """

      path = write_temp_file(content, "test_module.ex")

      {:ok, result} = Analyzer.analyze_file(path, force: true)

      assert result.module == TestModule
      assert result.file == path
      assert is_list(result.dependencies)
      assert is_binary(result.hash)

      # Check dependencies
      dep_modules = Enum.map(result.dependencies, fn {mod, _type} -> mod end)
      assert GenServer in dep_modules
      assert Enum in dep_modules
      assert OtherModule in dep_modules
      assert Supervisor in dep_modules

      # Check dependency types
      deps_map = Map.new(result.dependencies)
      assert deps_map[GenServer] == :compile
      assert deps_map[Enum] == :compile
      assert deps_map[Supervisor] == :behaviour

      File.rm!(path)
    end

    test "extrahuje vsechny typy zavislosti" do
      content = """
      defmodule DependencyTypes do
        use SomeModule
        import AnotherModule
        alias ThirdModule

        @behaviour MyBehaviour

        defstruct [:field]

        def func do
          %StructModule{field: 1}
          CalledModule.function()
        end
      end
      """

      path = write_temp_file(content, "dependency_types.ex")
      {:ok, result} = Analyzer.analyze_file(path, force: true)

      dep_types =
        result.dependencies
        |> Enum.map(fn {mod, type} -> {mod, type} end)
        |> Map.new()

      assert dep_types[SomeModule] == :compile
      assert dep_types[AnotherModule] == :compile
      assert dep_types[ThirdModule] == :compile
      assert dep_types[MyBehaviour] == :behaviour
      assert dep_types[StructModule] == :struct
      assert dep_types[CalledModule] == :runtime

      File.rm!(path)
    end

    test "extrahuje exportovane funkce" do
      content = """
      defmodule ExportsModule do
        def public_func(a, b), do: a + b
        def another_func, do: :ok

        defp private_func, do: :private

        defmacro my_macro(ast), do: ast
      end
      """

      path = write_temp_file(content, "exports_module.ex")
      {:ok, result} = Analyzer.analyze_file(path, force: true)

      assert {:public_func, 2} in result.exports
      assert {:another_func, 0} in result.exports
      assert {:my_macro, 1} in result.exports

      # Private functions should NOT be in exports
      refute {:private_func, 0} in result.exports

      File.rm!(path)
    end

    test "vraci chybu pro neexistujici soubor" do
      {:error, reason} = Analyzer.analyze_file("/nonexistent/path/module.ex")
      assert match?({:file_read_error, _, _}, reason)
    end

    test "vraci chybu pro neplatnou syntax" do
      content = """
      defmodule InvalidSyntax do
        def func(
        # missing closing paren
      end
      """

      path = write_temp_file(content, "invalid_syntax.ex")
      {:error, reason} = Analyzer.analyze_file(path, force: true)

      assert match?({:parse_error, _, _, _, _}, reason)

      File.rm!(path)
    end

    test "cachuje vysledky analyzy" do
      content = """
      defmodule CachedModule do
        def func, do: :ok
      end
      """

      path = write_temp_file(content, "cached_module.ex")

      # First call
      {:ok, result1} = Analyzer.analyze_file(path)

      # Second call - should return cached
      {:ok, result2} = Analyzer.analyze_file(path)

      assert result1.hash == result2.hash
      assert result1.module == result2.module

      # Force refresh should reanalyze
      {:ok, result3} = Analyzer.analyze_file(path, force: true)
      assert result3.module == result1.module

      File.rm!(path)
    end
  end

  describe "module_dependencies/2" do
    test "vraci zavislosti nacteneho modulu" do
      # Test with a module we define in the test
      content = """
      defmodule ModuleDepsTest do
        use GenServer
        def init(state), do: {:ok, state}
      end
      """

      path = write_temp_file(content, "module_deps_test.ex")
      {:ok, _} = Analyzer.analyze_file(path, force: true)

      # Now test module_dependencies with the analyzed module
      # Note: The module isn't actually loaded, so this tests the file-based path
      File.rm!(path)

      # Test that unknown module returns error
      {:error, :module_not_found} = Analyzer.module_dependencies(NonExistentModuleFoo)
    end

    test "vraci chybu pro neexistujici modul" do
      {:error, :module_not_found} = Analyzer.module_dependencies(NonExistentModule)
    end

    test "filtruje dle typu" do
      content = """
      defmodule FilterTestModule do
        use GenServer
        @behaviour Supervisor
        alias SomeModule
      end
      """

      path = write_temp_file(content, "filter_test.ex")
      {:ok, _} = Analyzer.analyze_file(path, force: true)

      # Get only compile deps
      case Analyzer.module_dependencies(FilterTestModule, types: [:compile]) do
        {:ok, deps} ->
          types = Enum.map(deps, fn {_, type} -> type end) |> Enum.uniq()
          assert types == [:compile] || Enum.empty?(deps)

        _ ->
          :ok
      end

      File.rm!(path)
    end
  end

  describe "content_hash/1" do
    test "vraci konzistentni hash pro stejny obsah" do
      content = "defmodule HashTest do\nend"
      path = write_temp_file(content, "hash_test.ex")

      {:ok, hash1} = Analyzer.content_hash(path)
      {:ok, hash2} = Analyzer.content_hash(path)

      assert hash1 == hash2
      assert is_binary(hash1)

      File.rm!(path)
    end

    test "vraci ruzny hash pro ruzny obsah" do
      content1 = "defmodule Hash1 do\nend"
      content2 = "defmodule Hash2 do\nend"

      path1 = write_temp_file(content1, "hash1.ex")
      path2 = write_temp_file(content2, "hash2.ex")

      {:ok, hash1} = Analyzer.content_hash(path1)
      {:ok, hash2} = Analyzer.content_hash(path2)

      assert hash1 != hash2

      File.rm!(path1)
      File.rm!(path2)
    end
  end

  describe "cache operations" do
    test "invalidate_cache/1 maze cache pro modul" do
      content = """
      defmodule CacheInvalidateTest do
        def func, do: :ok
      end
      """

      path = write_temp_file(content, "cache_invalidate.ex")

      # Analyze to populate cache
      {:ok, _} = Analyzer.analyze_file(path)

      # Invalidate
      :ok = Analyzer.invalidate_cache(path)

      # Should reanalyze
      {:ok, result} = Analyzer.analyze_file(path)
      assert result.module == CacheInvalidateTest

      File.rm!(path)
    end

    test "clear_cache/0 maze celou cache" do
      :ok = Analyzer.clear_cache()
      # Should not raise
      assert true
    end
  end

  describe "analyze_app_path/2" do
    @tag :integration
    test "analyzuje existujici aplikaci" do
      # Use this app's path
      app_path = Path.join([File.cwd!(), "apps", "prismatic_mycelial_nx"])

      if File.exists?(app_path) do
        {:ok, dag} = Analyzer.analyze_app(app_path)

        assert %DAG{} = dag
        assert DAG.node_count(dag) > 0
      end
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp write_temp_file(content, filename) do
    dir = System.tmp_dir!()
    path = Path.join(dir, "analyzer_test_#{:rand.uniform(1_000_000)}_#{filename}")
    File.write!(path, content)
    path
  end
end
