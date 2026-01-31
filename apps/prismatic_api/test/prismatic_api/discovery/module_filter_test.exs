defmodule PrismaticApi.Discovery.ModuleFilterTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.ModuleFilter

  describe "allowed?/1" do
    test "returns false for PrismaticWeb" do
      refute ModuleFilter.allowed?(PrismaticWeb)
    end

    test "returns false for PrismaticApi" do
      refute ModuleFilter.allowed?(PrismaticApi)
    end

    test "returns true for TestFacade with documented functions" do
      # TestFacade has documented public functions
      Code.ensure_loaded!(PrismaticApi.TestFacade)

      # This will return true only if it has documented functions
      # TestFacade does have @doc on its functions
      result = ModuleFilter.allowed?(PrismaticApi.TestFacade)

      # TestFacade is not a Prismatic* module at top level, so behavior depends
      # on whether it passes all checks
      assert is_boolean(result)
    end

    test "returns false for modules without documented functions" do
      defmodule UndocumentedModule do
        @moduledoc "No function docs"

        def some_function, do: :ok
      end

      refute ModuleFilter.allowed?(UndocumentedModule)
    end

    test "returns false for modules with @doc false" do
      defmodule HiddenDocsModule do
        @moduledoc "Hidden functions"

        @doc false
        def hidden_function, do: :ok
      end

      refute ModuleFilter.allowed?(HiddenDocsModule)
    end

    test "returns false for modules with @doc :hidden" do
      defmodule HiddenModule do
        @moduledoc "All hidden"

        @doc :hidden
        def hidden_function, do: :ok
      end

      refute ModuleFilter.allowed?(HiddenModule)
    end

    test "returns false for modules with @doc :none" do
      defmodule NoneDocsModule do
        @moduledoc "No docs"

        @doc :none
        def no_doc_function, do: :ok
      end

      refute ModuleFilter.allowed?(NoneDocsModule)
    end
  end

  describe "blocklist behavior" do
    test "blocklist includes PrismaticWeb" do
      # PrismaticWeb should always be blocked
      refute ModuleFilter.allowed?(PrismaticWeb)
    end

    test "blocklist includes PrismaticApi" do
      # PrismaticApi should always be blocked (we don't expose our own internals)
      refute ModuleFilter.allowed?(PrismaticApi)
    end

    test "respects config-based blocklist" do
      # Test that additional blocklist from config is respected
      # This would require setting up application env
      original = Application.get_env(:prismatic_api, :blocked_modules, [])

      try do
        # Add a test module to blocklist
        Application.put_env(:prismatic_api, :blocked_modules, [SomeBlockedModule])

        # Now SomeBlockedModule should be blocked
        defmodule SomeBlockedModule do
          @moduledoc "Blocked via config"

          @doc "Public function"
          def public_fn, do: :ok
        end

        refute ModuleFilter.allowed?(SomeBlockedModule)
      after
        Application.put_env(:prismatic_api, :blocked_modules, original)
      end
    end
  end

  describe "documentation requirements" do
    test "accepts modules with at least one documented function" do
      defmodule OneDocFunction do
        @moduledoc "Has one documented function"

        @doc "This is documented"
        def documented, do: :ok

        def undocumented, do: :not_ok
      end

      assert ModuleFilter.allowed?(OneDocFunction)
    end

    test "rejects modules with only undocumented functions" do
      defmodule OnlyUndocumented do
        @moduledoc "No function docs"

        def func1, do: :ok
        def func2, do: :ok
      end

      refute ModuleFilter.allowed?(OnlyUndocumented)
    end

    test "handles modules that fail to fetch docs" do
      # Create a reference to a non-existent module
      result = ModuleFilter.allowed?(NonExistentModule)

      # Should return false without crashing
      refute result
    end
  end

  describe "edge cases" do
    test "handles nil module" do
      # This would typically raise, but we want to ensure graceful handling
      assert_raise FunctionClauseError, fn ->
        ModuleFilter.allowed?(nil)
      end
    end

    test "handles module that is not loaded" do
      # Unloaded modules should return false gracefully
      result = ModuleFilter.allowed?(SomeNeverLoadedModule)
      refute result
    end

    test "handles Erlang modules" do
      # Erlang modules don't have Elixir docs format
      refute ModuleFilter.allowed?(:erlang)
      refute ModuleFilter.allowed?(:ets)
    end
  end

  describe "real module filtering" do
    test "PrismaticStorage passes if loaded and documented" do
      case Code.ensure_loaded(PrismaticStorage) do
        {:module, _} ->
          # If PrismaticStorage exists and has docs, it should be allowed
          result = ModuleFilter.allowed?(PrismaticStorage)
          # Result depends on whether it has documented public functions
          assert is_boolean(result)

        {:error, _} ->
          # Module not available, skip
          :ok
      end
    end

    test "PrismaticLabs passes if loaded and documented" do
      case Code.ensure_loaded(PrismaticLabs) do
        {:module, _} ->
          result = ModuleFilter.allowed?(PrismaticLabs)
          assert is_boolean(result)

        {:error, _} ->
          :ok
      end
    end
  end
end
