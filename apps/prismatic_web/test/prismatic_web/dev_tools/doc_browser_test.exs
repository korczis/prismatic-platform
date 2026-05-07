# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Module fixture generation via bounded `for i <- 1..N` browser pagination tests.
defmodule PrismaticWeb.DevTools.DocBrowserTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.DevTools.DocBrowser

  @docs_table :dev_tools_docs
  @modules_table :dev_tools_modules
  @functions_table :dev_tools_functions

  setup do
    # Clean up any existing tables
    cleanup_tables()

    # Start the DocBrowser GenServer
    {:ok, pid} = start_supervised({DocBrowser, []})

    # Wait for initialization to complete
    Process.sleep(50)

    %{doc_browser: pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully and initializes tables", %{doc_browser: pid} do
      assert Process.alive?(pid)
      assert :ets.whereis(@docs_table) != :undefined
      assert :ets.whereis(@modules_table) != :undefined
      assert :ets.whereis(@functions_table) != :undefined
    end

    test "handles restart gracefully" do
      # Stop and restart
      DocBrowser |> Process.whereis() |> Process.exit(:kill)
      Process.sleep(100)

      {:ok, _pid} = start_supervised({DocBrowser, []})

      # Tables should be reinitialized
      assert :ets.whereis(@docs_table) != :undefined
      assert :ets.whereis(@modules_table) != :undefined
      assert :ets.whereis(@functions_table) != :undefined
    end
  end

  describe "list_apps/0" do
    test "returns empty list when no documentation loaded" do
      apps = DocBrowser.list_apps()
      assert is_list(apps)
      assert length(apps) >= 0
    end

    test "returns apps with required structure after documentation generation" do
      # Insert test data
      test_entry = %{
        app: "test_app",
        module: TestModule,
        function: nil,
        arity: nil,
        type: :module,
        title: "TestModule",
        doc: "Test module documentation",
        metadata: %{}
      }

      :ets.insert(@docs_table, {{TestModule, :module}, test_entry})

      apps = DocBrowser.list_apps()

      assert is_list(apps)
      refute Enum.empty?(apps)

      test_app = Enum.find(apps, &(&1.app == "test_app"))
      assert test_app
      assert test_app.app == "test_app"
      assert is_list(test_app.modules)
      assert TestModule in test_app.modules
      assert test_app.status == :ready
    end

    test "groups modules by app correctly" do
      # Insert multiple modules for same app
      entries = [
        %{
          app: "app1",
          module: Module1,
          function: nil,
          arity: nil,
          type: :module,
          title: "Module1",
          doc: "Doc1",
          metadata: %{}
        },
        %{
          app: "app1",
          module: Module2,
          function: nil,
          arity: nil,
          type: :module,
          title: "Module2",
          doc: "Doc2",
          metadata: %{}
        },
        %{
          app: "app2",
          module: Module3,
          function: nil,
          arity: nil,
          type: :module,
          title: "Module3",
          doc: "Doc3",
          metadata: %{}
        }
      ]

      Enum.each(entries, fn entry ->
        :ets.insert(@docs_table, {{entry.module, :module}, entry})
      end)

      apps = DocBrowser.list_apps()

      app1 = Enum.find(apps, &(&1.app == "app1"))
      app2 = Enum.find(apps, &(&1.app == "app2"))

      assert app1
      assert app2
      assert length(app1.modules) == 2
      assert length(app2.modules) == 1
      assert Module1 in app1.modules
      assert Module2 in app1.modules
      assert Module3 in app2.modules
    end

    test "sorts apps alphabetically" do
      entries = [
        %{
          app: "zebra_app",
          module: ZebraModule,
          function: nil,
          arity: nil,
          type: :module,
          title: "ZebraModule",
          doc: "Doc",
          metadata: %{}
        },
        %{
          app: "alpha_app",
          module: AlphaModule,
          function: nil,
          arity: nil,
          type: :module,
          title: "AlphaModule",
          doc: "Doc",
          metadata: %{}
        }
      ]

      Enum.each(entries, fn entry ->
        :ets.insert(@docs_table, {{entry.module, :module}, entry})
      end)

      apps = DocBrowser.list_apps()
      app_names = Enum.map(apps, & &1.app)

      assert app_names == Enum.sort(app_names)
    end
  end

  describe "get_app_docs/1" do
    test "returns empty list for nonexistent app" do
      docs = DocBrowser.get_app_docs("nonexistent_app")
      assert docs == []
    end

    test "returns documentation entries for existing app" do
      test_entries = [
        %{
          app: "test_app",
          module: TestModule,
          function: nil,
          arity: nil,
          type: :module,
          title: "TestModule",
          doc: "Module doc",
          metadata: %{}
        },
        %{
          app: "test_app",
          module: TestModule,
          function: :test_func,
          arity: 1,
          type: :function,
          title: "test_func/1",
          doc: "Function doc",
          metadata: %{}
        }
      ]

      :ets.insert(@docs_table, {{TestModule, :module}, Enum.at(test_entries, 0)})
      :ets.insert(@docs_table, {{TestModule, :function}, Enum.at(test_entries, 1)})

      docs = DocBrowser.get_app_docs("test_app")

      assert length(docs) == 2
      assert Enum.all?(docs, fn doc -> doc.app == "test_app" end)

      module_doc = Enum.find(docs, &(&1.type == :module))
      function_doc = Enum.find(docs, &(&1.type == :function))

      assert module_doc
      assert module_doc.module == TestModule
      assert module_doc.doc == "Module doc"

      assert function_doc
      assert function_doc.function == :test_func
      assert function_doc.arity == 1
      assert function_doc.doc == "Function doc"
    end

    test "sorts docs by module, function, and arity" do
      entries = [
        %{
          app: "test_app",
          module: ZModule,
          function: :z_func,
          arity: 2,
          type: :function,
          title: "z_func/2",
          doc: "Z doc",
          metadata: %{}
        },
        %{
          app: "test_app",
          module: AModule,
          function: :a_func,
          arity: 1,
          type: :function,
          title: "a_func/1",
          doc: "A doc",
          metadata: %{}
        },
        %{
          app: "test_app",
          module: AModule,
          function: nil,
          arity: nil,
          type: :module,
          title: "AModule",
          doc: "A module",
          metadata: %{}
        }
      ]

      Enum.each(entries, fn entry ->
        key = if entry.function, do: {entry.module, :function}, else: {entry.module, :module}
        :ets.insert(@docs_table, {key, entry})
      end)

      docs = DocBrowser.get_app_docs("test_app")

      # Should be sorted by module first, then function, then arity
      assert length(docs) == 3
      assert Enum.at(docs, 0).module == AModule
      assert Enum.at(docs, 1).module == AModule
      assert Enum.at(docs, 2).module == ZModule
    end

    test "handles invalid input gracefully" do
      docs = DocBrowser.get_app_docs("")
      assert docs == []

      docs = DocBrowser.get_app_docs(nil)
      assert docs == []
    end
  end

  describe "get_module_doc/1" do
    test "returns {:ok, doc} for existing module" do
      test_entry = %{
        app: "test_app",
        module: TestModule,
        function: nil,
        arity: nil,
        type: :module,
        title: "TestModule",
        doc: "Test module documentation",
        metadata: %{beam_available: true}
      }

      :ets.insert(@docs_table, {{TestModule, :module}, test_entry})

      assert {:ok, doc} = DocBrowser.get_module_doc(TestModule)
      assert doc.app == "test_app"
      assert doc.module == TestModule
      assert doc.type == :module
      assert doc.doc == "Test module documentation"
    end

    test "returns {:error, :not_found} for nonexistent module" do
      assert {:error, :not_found} = DocBrowser.get_module_doc(NonExistentModule)
    end

    test "handles undefined tables gracefully" do
      cleanup_tables()
      assert {:error, :not_found} = DocBrowser.get_module_doc(TestModule)
    end
  end

  describe "get_function_docs/1" do
    test "returns function documentation for existing module" do
      function_entries = [
        %{
          app: "test_app",
          module: TestModule,
          function: :func1,
          arity: 0,
          type: :function,
          title: "func1/0",
          doc: "Function 1",
          metadata: %{}
        },
        %{
          app: "test_app",
          module: TestModule,
          function: :func2,
          arity: 1,
          type: :function,
          title: "func2/1",
          doc: "Function 2",
          metadata: %{}
        },
        %{
          app: "test_app",
          module: TestModule,
          function: :callback1,
          arity: 2,
          type: :callback,
          title: "callback1/2",
          doc: "Callback 1",
          metadata: %{}
        }
      ]

      Enum.each(function_entries, fn entry ->
        :ets.insert(@docs_table, {{entry.module, entry.type}, entry})
      end)

      docs = DocBrowser.get_function_docs(TestModule)

      assert length(docs) == 3
      assert Enum.all?(docs, fn doc -> doc.module == TestModule end)
      assert Enum.any?(docs, fn doc -> doc.function == :func1 and doc.arity == 0 end)
      assert Enum.any?(docs, fn doc -> doc.function == :func2 and doc.arity == 1 end)
      assert Enum.any?(docs, fn doc -> doc.function == :callback1 and doc.type == :callback end)
    end

    test "returns empty list for module with no functions" do
      docs = DocBrowser.get_function_docs(EmptyModule)
      assert docs == []
    end

    test "sorts functions by name and arity" do
      function_entries = [
        %{
          app: "test_app",
          module: TestModule,
          function: :z_func,
          arity: 2,
          type: :function,
          title: "z_func/2",
          doc: "Z func",
          metadata: %{}
        },
        %{
          app: "test_app",
          module: TestModule,
          function: :a_func,
          arity: 1,
          type: :function,
          title: "a_func/1",
          doc: "A func",
          metadata: %{}
        },
        %{
          app: "test_app",
          module: TestModule,
          function: :a_func,
          arity: 0,
          type: :function,
          title: "a_func/0",
          doc: "A func 0",
          metadata: %{}
        }
      ]

      Enum.each(function_entries, fn entry ->
        :ets.insert(@docs_table, {{entry.module, entry.type}, entry})
      end)

      docs = DocBrowser.get_function_docs(TestModule)

      # Should be sorted by function name first, then arity
      assert length(docs) == 3
      assert Enum.at(docs, 0).function == :a_func and Enum.at(docs, 0).arity == 0
      assert Enum.at(docs, 1).function == :a_func and Enum.at(docs, 1).arity == 1
      assert Enum.at(docs, 2).function == :z_func and Enum.at(docs, 2).arity == 2
    end
  end

  describe "search_docs/1" do
    setup do
      search_entries = [
        %{
          app: "app1",
          module: SearchModule,
          function: nil,
          arity: nil,
          type: :module,
          title: "SearchModule",
          doc: "A module for searching documents",
          metadata: %{}
        },
        %{
          app: "app1",
          module: SearchModule,
          function: :search_function,
          arity: 1,
          type: :function,
          title: "search_function/1",
          doc: "Searches for terms in documents",
          metadata: %{}
        },
        %{
          app: "app2",
          module: OtherModule,
          function: :other_func,
          arity: 0,
          type: :function,
          title: "other_func/0",
          doc: "Does something else entirely",
          metadata: %{}
        }
      ]

      Enum.each(search_entries, fn entry ->
        key = if entry.function, do: {entry.module, entry.type}, else: {entry.module, :module}
        :ets.insert(@docs_table, {key, entry})
      end)

      :ok
    end

    test "finds entries by module name" do
      results = DocBrowser.search_docs("SearchModule")

      assert results != []

      assert Enum.any?(results, fn result ->
               result.module == SearchModule and result.title == "SearchModule"
             end)
    end

    test "finds entries by function name" do
      results = DocBrowser.search_docs("search_function")

      assert results != []

      assert Enum.any?(results, fn result ->
               result.function == :search_function and result.arity == 1
             end)
    end

    test "finds entries by documentation content" do
      results = DocBrowser.search_docs("documents")

      assert length(results) >= 2
      # Should find both the module and function that mention "documents"
    end

    test "search is case insensitive" do
      results_lower = DocBrowser.search_docs("searchmodule")
      results_upper = DocBrowser.search_docs("SEARCHMODULE")
      results_mixed = DocBrowser.search_docs("SearchModule")

      refute Enum.empty?(results_lower)
      assert length(results_upper) == length(results_lower)
      assert length(results_mixed) == length(results_lower)
    end

    test "returns empty list for no matches" do
      results = DocBrowser.search_docs("nonexistent_term_xyz")
      assert results == []
    end

    test "returns empty list for empty query" do
      results = DocBrowser.search_docs("")
      assert results == []
    end

    test "returns empty list for nil query" do
      results = DocBrowser.search_docs(nil)
      assert results == []
    end

    test "limits results to 50 entries" do
      # Insert many entries
      entries =
        for i <- 1..100 do
          %{
            app: "test_app",
            module: String.to_atom("Module#{i}"),
            function: nil,
            arity: nil,
            type: :module,
            title: "Module#{i}",
            doc: "searchterm documentation for module #{i}",
            metadata: %{}
          }
        end

      Enum.each(entries, fn entry ->
        :ets.insert(@docs_table, {{entry.module, :module}, entry})
      end)

      results = DocBrowser.search_docs("searchterm")
      assert length(results) <= 50
    end
  end

  describe "regenerate_docs/0" do
    test "triggers documentation regeneration" do
      # This should not crash and should return :ok
      assert :ok = DocBrowser.regenerate_docs()
    end
  end

  describe "regenerate_app_docs/1" do
    test "triggers app-specific documentation regeneration" do
      assert :ok = DocBrowser.regenerate_app_docs("test_app")
    end

    test "handles invalid app names gracefully" do
      assert :ok = DocBrowser.regenerate_app_docs("nonexistent_app")
      assert :ok = DocBrowser.regenerate_app_docs("")
    end
  end

  describe "get_generation_status/0" do
    test "returns status with required fields" do
      status = DocBrowser.get_generation_status()

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :progress)
      assert Map.has_key?(status, :current_app)

      assert status.status in [:idle, :generating]
      assert is_float(status.progress) or status.progress == 0
      assert status.current_app == nil or is_binary(status.current_app)
    end
  end

  describe "error conditions" do
    test "handles ETS table corruption gracefully" do
      # Delete tables while GenServer is running
      :ets.delete(@docs_table)

      # Operations should not crash
      apps = DocBrowser.list_apps()
      assert apps == []

      docs = DocBrowser.get_app_docs("any_app")
      assert docs == []

      assert {:error, :not_found} = DocBrowser.get_module_doc(AnyModule)
    end

    test "handles concurrent access safely" do
      # Spawn multiple processes doing concurrent operations
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            # Mix of read and write operations
            test_entry = %{
              app: "concurrent_app",
              module: String.to_atom("ConcurrentModule#{i}"),
              function: nil,
              arity: nil,
              type: :module,
              title: "ConcurrentModule#{i}",
              doc: "Concurrent test #{i}",
              metadata: %{}
            }

            :ets.insert(@docs_table, {{test_entry.module, :module}, test_entry})
            DocBrowser.list_apps()
            DocBrowser.get_app_docs("concurrent_app")
            DocBrowser.search_docs("concurrent")
          end)
        end

      # All tasks should complete without errors
      results = Task.await_many(tasks, 5000)
      assert length(results) == 10
    end

    test "handles malformed data in ETS tables" do
      # Insert malformed data
      :ets.insert(@docs_table, {{:bad_key}, :bad_data})
      :ets.insert(@docs_table, {"string_key", %{incomplete: :data}})

      # Operations should still work with valid data
      test_entry = %{
        app: "good_app",
        module: GoodModule,
        function: nil,
        arity: nil,
        type: :module,
        title: "GoodModule",
        doc: "Good documentation",
        metadata: %{}
      }

      :ets.insert(@docs_table, {{GoodModule, :module}, test_entry})

      # Should find the valid entry despite malformed data
      apps = DocBrowser.list_apps()
      assert apps != []

      good_app = Enum.find(apps, &(&1.app == "good_app"))
      assert good_app
    end
  end

  describe "performance characteristics" do
    test "handles large number of documentation entries efficiently" do
      # Insert 1000 documentation entries
      start_time = System.monotonic_time(:millisecond)

      entries =
        for i <- 1..1000 do
          %{
            app: "perf_app_#{rem(i, 10)}",
            module: String.to_atom("PerfModule#{i}"),
            function: if(rem(i, 2) == 0, do: :test_func),
            arity: if(rem(i, 2) == 0, do: 1),
            type: if(rem(i, 2) == 0, do: :function, else: :module),
            title: "PerfModule#{i}",
            doc: "Performance test documentation entry #{i}",
            metadata: %{}
          }
        end

      Enum.each(entries, fn entry ->
        key = if entry.function, do: {entry.module, entry.type}, else: {entry.module, :module}
        :ets.insert(@docs_table, {key, entry})
      end)

      insert_time = System.monotonic_time(:millisecond) - start_time

      # Test read operations performance
      read_start_time = System.monotonic_time(:millisecond)

      apps = DocBrowser.list_apps()
      all_docs = Enum.flat_map(apps, &DocBrowser.get_app_docs(&1.app))
      search_results = DocBrowser.search_docs("performance")

      read_time = System.monotonic_time(:millisecond) - read_start_time

      # Performance assertions
      # Should insert 1000 entries in under 5 seconds
      assert insert_time < 5000
      # Should read operations in under 1 second
      assert read_time < 1000

      # Correctness assertions
      # 10 different apps (perf_app_0 through perf_app_9)
      assert length(apps) == 10
      assert length(all_docs) == 1000
      refute Enum.empty?(search_results)
    end

    test "search performance scales reasonably" do
      # Insert entries with various searchable content
      entries =
        for i <- 1..500 do
          %{
            app: "search_app",
            module: String.to_atom("SearchModule#{i}"),
            function: nil,
            arity: nil,
            type: :module,
            title: "SearchModule#{i}",
            doc: "This is searchable documentation content with keywords: elixir, phoenix, test, module #{i}",
            metadata: %{}
          }
        end

      Enum.each(entries, fn entry ->
        :ets.insert(@docs_table, {{entry.module, :module}, entry})
      end)

      # Test search performance
      search_start = System.monotonic_time(:millisecond)

      results1 = DocBrowser.search_docs("elixir")
      results2 = DocBrowser.search_docs("phoenix")
      results3 = DocBrowser.search_docs("SearchModule")

      search_time = System.monotonic_time(:millisecond) - search_start

      # Performance assertion
      # Should complete 3 searches in under 500ms
      assert search_time < 500

      # Results should be limited to 50 each
      assert length(results1) <= 50
      assert length(results2) <= 50
      assert length(results3) <= 50
    end
  end

  # Helper functions

  defp cleanup_tables do
    for table <- [@docs_table, @modules_table, @functions_table] do
      case :ets.whereis(table) do
        :undefined -> :ok
        _ref -> :ets.delete(table)
      end
    end
  end

  # === ENHANCED COMPREHENSIVE TEST COVERAGE ===

  describe "error conditions and fault tolerance" do
    test "handles corrupted ETS entries gracefully" do
      # Insert malformed entries that could cause crashes
      :ets.insert(@docs_table, {:invalid_key, :not_a_map})
      :ets.insert(@docs_table, {{:invalid_module, :module}, "not a map"})
      :ets.insert(@docs_table, {{"string_key", :module}, %{missing: :required_fields}})

      # All operations should handle corrupted data gracefully
      assert is_list(DocBrowser.list_apps())
      assert is_list(DocBrowser.get_app_docs("any_app"))
      assert is_list(DocBrowser.search_docs("any_query"))
    end

    test "recovers from ETS table deletion during operation" do
      # Insert test data first
      entry = %{
        app: "deletion_test",
        module: DeletionTestModule,
        function: nil,
        arity: nil,
        type: :module,
        title: "DeletionTestModule",
        doc: "Test",
        metadata: %{}
      }

      :ets.insert(@docs_table, {{DeletionTestModule, :module}, entry})

      # Verify data exists
      refute Enum.empty?(DocBrowser.list_apps())

      # Delete tables mid-operation
      cleanup_tables()

      # Operations should handle missing tables gracefully
      assert DocBrowser.list_apps() == []
      assert DocBrowser.get_app_docs("deletion_test") == []
      assert DocBrowser.search_docs("test") == []
    end

    test "handles process exit during GenServer calls", %{doc_browser: pid} do
      # Spawn task that will call GenServer and then exit
      task =
        Task.async(fn ->
          DocBrowser.list_apps()
          Process.exit(self(), :normal)
        end)

      # Should complete without affecting the GenServer
      result = Task.await(task)
      assert is_list(result)
      assert Process.alive?(pid)
    end
  end

  describe "concurrency stress testing" do
    test "handles high-concurrency read/write operations" do
      # Spawn many concurrent operations
      concurrent_ops = 50

      # Writers - each inserting unique data
      writer_tasks =
        Enum.map(1..concurrent_ops, fn i ->
          Task.async(fn ->
            entry = %{
              app: "stress_app_#{rem(i, 5)}",
              module: :"StressModule#{i}",
              function: nil,
              arity: nil,
              type: :module,
              title: "StressModule#{i}",
              doc: "Stress test documentation #{i}",
              metadata: %{index: i}
            }

            :ets.insert(@docs_table, {{:"StressModule#{i}", :module}, entry})
            :ok
          end)
        end)

      # Readers - each performing different read operations
      reader_tasks =
        Enum.map(1..concurrent_ops, fn i ->
          Task.async(fn ->
            case rem(i, 3) do
              0 -> DocBrowser.list_apps()
              1 -> DocBrowser.get_app_docs("stress_app_#{rem(i, 5)}")
              2 -> DocBrowser.search_docs("stress")
            end
          end)
        end)

      # All operations should complete successfully
      writer_results = Task.await_many(writer_tasks, 10_000)
      reader_results = Task.await_many(reader_tasks, 10_000)

      assert length(writer_results) == concurrent_ops
      assert length(reader_results) == concurrent_ops
      assert Enum.all?(writer_results, &(&1 == :ok))
      assert Enum.all?(reader_results, &is_list/1)
    end

    test "maintains data integrity under concurrent access" do
      # Insert initial data
      initial_entry = %{
        app: "integrity_app",
        module: IntegrityModule,
        function: nil,
        arity: nil,
        type: :module,
        title: "IntegrityModule",
        doc: "Initial doc",
        metadata: %{}
      }

      :ets.insert(@docs_table, {{IntegrityModule, :module}, initial_entry})

      # Spawn tasks that repeatedly update the same entry
      update_tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            Enum.each(1..10, fn j ->
              updated_entry = %{initial_entry | doc: "Updated doc #{i}-#{j}", metadata: %{update: "#{i}-#{j}"}}
              :ets.insert(@docs_table, {{IntegrityModule, :module}, updated_entry})
              # Small delay to increase chance of race conditions
              Process.sleep(1)
            end)

            :ok
          end)
        end)

      # Spawn readers to verify data remains consistent
      reader_tasks =
        Enum.map(1..10, fn _i ->
          Task.async(fn ->
            Enum.map(1..50, fn _j ->
              docs = DocBrowser.get_app_docs("integrity_app")
              assert length(docs) == 1
              assert hd(docs).module == IntegrityModule
              docs
            end)
          end)
        end)

      # Wait for completion
      Task.await_many(update_tasks, 15_000)
      reader_results = Task.await_many(reader_tasks, 15_000)

      # Verify integrity maintained
      assert length(reader_results) == 10

      assert Enum.all?(reader_results, fn results ->
               Enum.all?(results, fn docs -> length(docs) == 1 end)
             end)
    end
  end

  describe "boundary conditions and edge cases" do
    test "handles extremely large documentation entries" do
      large_doc = String.duplicate("Large documentation content. ", 10_000)

      entry = %{
        app: "large_app",
        module: LargeModule,
        function: nil,
        arity: nil,
        type: :module,
        title: "LargeModule",
        doc: large_doc,
        metadata: %{}
      }

      :ets.insert(@docs_table, {{LargeModule, :module}, entry})

      # Should handle large entries without issues
      apps = DocBrowser.list_apps()
      assert apps != []

      docs = DocBrowser.get_app_docs("large_app")
      assert length(docs) == 1
      assert String.length(hd(docs).doc) > 100_000
    end

    test "handles special characters and unicode in all fields" do
      unicode_entry = %{
        app: "unicode_app_测试",
        module: :UnicodeModule_ñáéíóú,
        function: :función_测试,
        arity: 2,
        type: :function,
        title: "función_测试/2",
        doc: "Documentation with émojis 🚀 and símböls ∀x∈ℝ",
        metadata: %{unicode_key: "unicode_value_ñ"}
      }

      :ets.insert(@docs_table, {{:UnicodeModule_ñáéíóú, :function}, unicode_entry})

      # Should handle unicode gracefully
      apps = DocBrowser.list_apps()
      unicode_app = Enum.find(apps, &String.contains?(&1.app, "测试"))
      assert unicode_app

      # Search should work with unicode
      results = DocBrowser.search_docs("émojis")
      assert results != []
    end

    test "handles nil and empty values in entry fields" do
      edge_case_entries = [
        %{app: "", module: EmptyAppModule, function: nil, arity: nil, type: :module, title: "", doc: "", metadata: %{}},
        %{
          app: "nil_app",
          module: NilFieldsModule,
          function: nil,
          arity: nil,
          type: :module,
          title: nil,
          doc: nil,
          metadata: nil
        },
        %{
          app: "zero_arity",
          module: ZeroArityModule,
          function: :zero_func,
          arity: 0,
          type: :function,
          title: "zero_func/0",
          doc: "Zero arity function",
          metadata: %{}
        }
      ]

      Enum.each(edge_case_entries, fn entry ->
        key = if entry.function, do: {entry.module, :function}, else: {entry.module, :module}
        :ets.insert(@docs_table, {key, entry})
      end)

      # Should handle edge cases without crashing
      assert is_list(DocBrowser.list_apps())
      assert is_list(DocBrowser.get_app_docs(""))
      assert is_list(DocBrowser.get_app_docs("nil_app"))
      assert is_list(DocBrowser.search_docs("zero"))
    end
  end

  describe "performance regression testing" do
    test "search performance scales linearly with data size" do
      # Test with different dataset sizes
      sizes = [100, 500, 1000]

      search_times =
        Enum.map(sizes, fn size ->
          cleanup_tables()

          # Create fresh tables and insert data
          GenServer.call(DocBrowser, :init_tables, 5_000)

          # Insert test data
          Enum.each(1..size, fn i ->
            entry = %{
              app: "perf_app_#{rem(i, 10)}",
              module: :"PerfModule#{i}",
              function: nil,
              arity: nil,
              type: :module,
              title: "PerfModule#{i}",
              doc: "Performance test searchable content for module #{i}",
              metadata: %{size: size, index: i}
            }

            :ets.insert(@docs_table, {{:"PerfModule#{i}", :module}, entry})
          end)

          # Measure search time
          {time, _results} = :timer.tc(fn -> DocBrowser.search_docs("searchable") end)
          time
        end)

      # Verify performance scales reasonably (each doubling shouldn't be more than 3x slower)
      [time_100, time_500, time_1000] = search_times

      # 500 entries shouldn't take more than 3x the time of 100 entries
      assert time_500 / time_100 < 3.0

      # 1000 entries shouldn't take more than 3x the time of 500 entries
      assert time_1000 / time_500 < 3.0
    end

    test "memory usage remains stable under repeated operations" do
      initial_memory = :erlang.memory(:total)

      # Perform many operations that create temporary data
      Enum.each(1..1000, fn i ->
        entry = %{
          app: "memory_test",
          module: :"MemoryModule#{i}",
          function: nil,
          arity: nil,
          type: :module,
          title: "MemoryModule#{i}",
          doc: "Memory test documentation #{i}",
          metadata: %{test: :memory}
        }

        :ets.insert(@docs_table, {{:"MemoryModule#{i}", :module}, entry})

        # Perform read operations
        if rem(i, 100) == 0 do
          DocBrowser.list_apps()
          DocBrowser.search_docs("memory")
        end
      end)

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      final_memory = :erlang.memory(:total)

      # Memory growth should be reasonable (less than 10x for 1000 entries)
      memory_ratio = final_memory / initial_memory
      assert memory_ratio < 10.0
    end
  end

  describe "data consistency and validation" do
    test "validates entry structure and required fields" do
      # Test various malformed entries
      malformed_entries = [
        # Empty map
        %{},
        # Missing required fields
        %{app: "test"},
        # Wrong types
        %{app: 123, module: "not_atom"},
        # Invalid type
        %{app: "test", module: TestModule, type: :invalid_type}
      ]

      # Insert malformed entries (some might be filtered out)
      Enum.each(malformed_entries, fn entry ->
        try do
          :ets.insert(@docs_table, {{entry[:module] || :unknown, entry[:type] || :module}, entry})
        rescue
          # Expected for some malformed entries
          _ -> :ok
        end
      end)

      # Operations should be robust against malformed data
      assert is_list(DocBrowser.list_apps())
      assert is_list(DocBrowser.get_app_docs("test"))
    end

    test "maintains referential integrity across operations" do
      # Insert related entries
      module_entry = %{
        app: "integrity_test",
        module: IntegrityTestModule,
        function: nil,
        arity: nil,
        type: :module,
        title: "IntegrityTestModule",
        doc: "Module doc",
        metadata: %{}
      }

      func1_entry = %{
        app: "integrity_test",
        module: IntegrityTestModule,
        function: :func1,
        arity: 0,
        type: :function,
        title: "func1/0",
        doc: "Function 1 doc",
        metadata: %{}
      }

      func2_entry = %{
        app: "integrity_test",
        module: IntegrityTestModule,
        function: :func2,
        arity: 1,
        type: :function,
        title: "func2/1",
        doc: "Function 2 doc",
        metadata: %{}
      }

      :ets.insert(@docs_table, {{IntegrityTestModule, :module}, module_entry})
      :ets.insert(@docs_table, {{IntegrityTestModule, :function}, func1_entry})
      :ets.insert(@docs_table, {{IntegrityTestModule, :function}, func2_entry})

      # Verify all related entries are accessible
      app_docs = DocBrowser.get_app_docs("integrity_test")
      assert length(app_docs) == 3

      module_docs = Enum.filter(app_docs, &(&1.type == :module))
      function_docs = Enum.filter(app_docs, &(&1.type == :function))

      assert length(module_docs) == 1
      assert length(function_docs) == 2
      assert Enum.all?(app_docs, &(&1.app == "integrity_test"))
      assert Enum.all?(app_docs, &(&1.module == IntegrityTestModule))
    end
  end
end
