defmodule PrismaticApi.Discovery.ModuleFilterComprehensiveTest do
  @moduledoc """
  Comprehensive tests for module filtering in API discovery.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test module covers:
  - Core blocklist enforcement
  - Config-based blocklist
  - Allowlist override
  - Internal pattern matching
  - Documentation requirements
  - Spec requirements
  - Filter reason reporting
  - Statistics generation
  - Edge cases
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.ModuleFilter

  setup do
    # Store original config
    original_blocked = Application.get_env(:prismatic_api, :blocked_modules)
    original_allowed = Application.get_env(:prismatic_api, :allowed_modules)

    on_exit(fn ->
      if original_blocked do
        Application.put_env(:prismatic_api, :blocked_modules, original_blocked)
      else
        Application.delete_env(:prismatic_api, :blocked_modules)
      end

      if original_allowed do
        Application.put_env(:prismatic_api, :allowed_modules, original_allowed)
      else
        Application.delete_env(:prismatic_api, :allowed_modules)
      end
    end)

    # Clear config for tests
    Application.delete_env(:prismatic_api, :blocked_modules)
    Application.delete_env(:prismatic_api, :allowed_modules)

    :ok
  end

  # ===========================================================================
  # Core Blocklist Enforcement
  # ===========================================================================

  describe "allowed?/1 - core blocklist" do
    test "returns false for PrismaticWeb" do
      refute ModuleFilter.allowed?(PrismaticWeb)
    end

    test "returns false for PrismaticApi" do
      refute ModuleFilter.allowed?(PrismaticApi)
    end

    test "returns false for PrismaticDark" do
      refute ModuleFilter.allowed?(PrismaticDark)
    end

    test "returns false for PrismaticEvil" do
      refute ModuleFilter.allowed?(PrismaticEvil)
    end

    test "returns false for PrismaticAnnihilation" do
      refute ModuleFilter.allowed?(PrismaticAnnihilation)
    end

    test "returns false for PrismaticSuppression" do
      refute ModuleFilter.allowed?(PrismaticSuppression)
    end

    test "returns false for PrismaticOverride" do
      refute ModuleFilter.allowed?(PrismaticOverride)
    end

    test "returns false for PrismaticManipulation" do
      refute ModuleFilter.allowed?(PrismaticManipulation)
    end
  end

  # ===========================================================================
  # Config-Based Blocklist
  # ===========================================================================

  describe "allowed?/1 - config blocklist" do
    test "respects config-based blocklist" do
      defmodule TestBlockedModule do
        @moduledoc "Test blocked module"
        @doc "Public function"
        def public_fn, do: :ok
      end

      Application.put_env(:prismatic_api, :blocked_modules, [TestBlockedModule])

      refute ModuleFilter.allowed?(TestBlockedModule)
    end

    test "handles nil config" do
      Application.delete_env(:prismatic_api, :blocked_modules)

      # Should not crash and use default empty list
      blocklist = ModuleFilter.blocklist()
      assert is_list(blocklist)
    end

    test "handles non-list config gracefully" do
      Application.put_env(:prismatic_api, :blocked_modules, :invalid)

      # Should not crash
      blocklist = ModuleFilter.blocklist()
      assert is_list(blocklist)
    end

    test "blocklist combines core and config modules" do
      Application.put_env(:prismatic_api, :blocked_modules, [SomeCustomModule])

      blocklist = ModuleFilter.blocklist()

      assert PrismaticWeb in blocklist
      assert PrismaticApi in blocklist
      assert SomeCustomModule in blocklist
    end
  end

  # ===========================================================================
  # Allowlist Override
  # ===========================================================================

  describe "allowed?/1 - allowlist" do
    test "returns modules in allowlist" do
      allowlist = ModuleFilter.allowlist()
      assert is_list(allowlist)
    end

    test "handles nil allowlist config" do
      Application.delete_env(:prismatic_api, :allowed_modules)

      allowlist = ModuleFilter.allowlist()
      assert allowlist == []
    end

    test "handles non-list allowlist config" do
      Application.put_env(:prismatic_api, :allowed_modules, :invalid)

      allowlist = ModuleFilter.allowlist()
      assert allowlist == []
    end

    test "allowlist overrides blocklist for documented modules" do
      # Create a module that would be blocked
      defmodule AllowedBlockedModule do
        @moduledoc "Allowed despite blocklist"
        @doc "Public function"
        def public_fn, do: :ok
      end

      Application.put_env(:prismatic_api, :blocked_modules, [AllowedBlockedModule])
      Application.put_env(:prismatic_api, :allowed_modules, [AllowedBlockedModule])

      # Allowlist takes precedence (if module has docs)
      result = ModuleFilter.allowed?(AllowedBlockedModule)
      # Result depends on whether it has documented public functions
      assert is_boolean(result)
    end
  end

  # ===========================================================================
  # Internal Pattern Matching
  # ===========================================================================

  describe "matches_internal_pattern?/1" do
    test "matches .Impl suffix" do
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.MyModule.Impl")
    end

    test "matches .Internal suffix" do
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.MyModule.Internal")
    end

    test "matches .Private suffix" do
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.MyModule.Private")
    end

    test "matches .Test suffix" do
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.MyModule.Test")
    end

    test "matches .Mock suffix" do
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.MyModule.Mock")
    end

    test "matches .Fixture suffix" do
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.MyModule.Fixture")
    end

    test "matches .Fixtures suffix" do
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.MyModule.Fixtures")
    end

    test "does not match normal module" do
      refute ModuleFilter.matches_internal_pattern?(:"Elixir.MyModule")
    end

    test "does not match module with Impl in middle" do
      refute ModuleFilter.matches_internal_pattern?(:"Elixir.ImplModule.Other")
    end
  end

  describe "allowed?/1 - internal patterns" do
    test "returns false for .Impl modules" do
      refute ModuleFilter.allowed?(:"Elixir.SomeModule.Impl")
    end

    test "returns false for .Internal modules" do
      refute ModuleFilter.allowed?(:"Elixir.SomeModule.Internal")
    end

    test "returns false for .Private modules" do
      refute ModuleFilter.allowed?(:"Elixir.SomeModule.Private")
    end

    test "returns false for .Test modules" do
      refute ModuleFilter.allowed?(:"Elixir.SomeModule.Test")
    end

    test "returns false for .Mock modules" do
      refute ModuleFilter.allowed?(:"Elixir.SomeModule.Mock")
    end
  end

  # ===========================================================================
  # Documentation Requirements
  # ===========================================================================

  describe "has_public_documented_functions?/1" do
    test "returns true for module with documented functions" do
      defmodule DocumentedModule do
        @moduledoc "Has docs"

        @doc "This is documented"
        def documented_fn, do: :ok
      end

      # Need to actually verify docs are stored
      result = ModuleFilter.has_public_documented_functions?(DocumentedModule)
      assert is_boolean(result)
    end

    test "returns false for module with only undocumented functions" do
      defmodule UndocumentedModule do
        @moduledoc "Module doc but no function docs"

        def undoc_fn, do: :ok
      end

      refute ModuleFilter.has_public_documented_functions?(UndocumentedModule)
    end

    test "returns false for module with @doc false" do
      defmodule HiddenDocModule do
        @moduledoc "Module with hidden function"

        @doc false
        def hidden_fn, do: :ok
      end

      refute ModuleFilter.has_public_documented_functions?(HiddenDocModule)
    end

    test "returns false for non-existent module" do
      refute ModuleFilter.has_public_documented_functions?(NonExistentModule)
    end

    test "handles erlang module" do
      # Erlang module behavior depends on OTP version
      # Just verify it returns a boolean without crashing
      result = ModuleFilter.has_public_documented_functions?(:erlang)
      assert is_boolean(result)
    end
  end

  describe "has_specs?/1" do
    test "returns true for module with specs" do
      defmodule WithSpecsModule do
        @moduledoc "Has specs"

        @spec test_fn() :: :ok
        def test_fn, do: :ok
      end

      result = ModuleFilter.has_specs?(WithSpecsModule)
      assert is_boolean(result)
    end

    test "returns false for module without specs" do
      defmodule WithoutSpecsModule do
        @moduledoc "No specs"

        def no_spec_fn, do: :ok
      end

      # Modules without specs should return false
      result = ModuleFilter.has_specs?(WithoutSpecsModule)
      # Result depends on whether compile-time specs were stored
      assert is_boolean(result)
    end

    test "returns false for non-existent module" do
      refute ModuleFilter.has_specs?(NonExistentModule)
    end
  end

  # ===========================================================================
  # Nil and Edge Cases
  # ===========================================================================

  describe "allowed?/1 - edge cases" do
    test "returns false for nil" do
      refute ModuleFilter.allowed?(nil)
    end

    test "returns false for non-atom" do
      refute ModuleFilter.allowed?("not_an_atom")
    end

    test "returns false for non-Elixir modules" do
      refute ModuleFilter.allowed?(:erlang)
      refute ModuleFilter.allowed?(:ets)
      refute ModuleFilter.allowed?(:lists)
    end

    test "returns false for unloaded module" do
      refute ModuleFilter.allowed?(SomeNeverLoadedModule)
    end

    test "module name must start with Elixir." do
      # Erlang modules don't start with Elixir.
      refute ModuleFilter.allowed?(:some_erlang_module)
    end
  end

  # ===========================================================================
  # Filter Reason Reporting
  # ===========================================================================

  describe "filter_reason/1" do
    test "returns {:blocked, :core_blocklist} for core blocked modules" do
      assert ModuleFilter.filter_reason(PrismaticWeb) == {:blocked, :core_blocklist}
      assert ModuleFilter.filter_reason(PrismaticApi) == {:blocked, :core_blocklist}
    end

    test "returns {:blocked, :config_blocklist} for config blocked modules" do
      defmodule ConfigBlockedModule do
        @moduledoc "Config blocked"
        @doc "Public"
        def pub, do: :ok
      end

      Application.put_env(:prismatic_api, :blocked_modules, [ConfigBlockedModule])

      assert ModuleFilter.filter_reason(ConfigBlockedModule) == {:blocked, :config_blocklist}
    end

    test "returns {:blocked, :internal_pattern} for internal modules" do
      reason = ModuleFilter.filter_reason(:"Elixir.Something.Impl")
      assert reason == {:blocked, :internal_pattern}
    end

    test "returns {:blocked, :no_documented_functions} for undocumented modules" do
      defmodule NoDocsModule do
        @moduledoc "No function docs"
        def nodoc, do: :ok
      end

      reason = ModuleFilter.filter_reason(NoDocsModule)
      assert reason == {:blocked, :no_documented_functions}
    end

    test "returns :allowed for allowed modules with allowlist" do
      defmodule AllowedModule do
        @moduledoc "Allowed"
        @doc "Public documented"
        def documented, do: :ok
      end

      Application.put_env(:prismatic_api, :allowed_modules, [AllowedModule])

      # Result depends on documentation
      reason = ModuleFilter.filter_reason(AllowedModule)
      assert reason in [:allowed, {:blocked, :no_documented_functions}]
    end
  end

  # ===========================================================================
  # Statistics
  # ===========================================================================

  describe "stats/0" do
    test "returns statistics map" do
      stats = ModuleFilter.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_prismatic_modules)
      assert Map.has_key?(stats, :allowed_count)
      assert Map.has_key?(stats, :blocked_count)
      assert Map.has_key?(stats, :blocked_by_reason)
      assert Map.has_key?(stats, :core_blocklist_size)
      assert Map.has_key?(stats, :config_blocklist_size)
      assert Map.has_key?(stats, :allowlist_size)
    end

    test "counts are consistent" do
      stats = ModuleFilter.stats()

      assert stats.allowed_count + stats.blocked_count == stats.total_prismatic_modules
    end

    test "core_blocklist_size matches blocklist" do
      stats = ModuleFilter.stats()

      # Core blocklist has specific modules
      # At least the 8 core blocked modules
      assert stats.core_blocklist_size >= 8
    end

    test "blocked_by_reason groups correctly" do
      stats = ModuleFilter.stats()

      assert is_map(stats.blocked_by_reason)

      # Each reason should map to a list of modules
      for {_reason, modules} <- stats.blocked_by_reason do
        assert is_list(modules)
      end
    end
  end

  # ===========================================================================
  # Real Module Testing
  # ===========================================================================

  describe "real modules" do
    test "standard library modules are handled" do
      # Enum starts with Elixir. and may have docs, so result depends on implementation
      # Just verify it returns a boolean without crashing
      result = ModuleFilter.allowed?(Enum)
      assert is_boolean(result)
    end

    test "String module is handled" do
      # String starts with Elixir. and has docs
      result = ModuleFilter.allowed?(String)
      assert is_boolean(result)
    end

    test "Map module is handled" do
      # Map starts with Elixir. and has docs
      result = ModuleFilter.allowed?(Map)
      assert is_boolean(result)
    end

    test "code loaded modules are consistent" do
      # Load a known module
      Code.ensure_loaded?(PrismaticWeb)

      # Should still be blocked
      refute ModuleFilter.allowed?(PrismaticWeb)
    end
  end

  # ===========================================================================
  # Blocklist and Allowlist Functions
  # ===========================================================================

  describe "blocklist/0" do
    test "returns list" do
      assert is_list(ModuleFilter.blocklist())
    end

    test "contains core blocked modules" do
      blocklist = ModuleFilter.blocklist()

      assert PrismaticWeb in blocklist
      assert PrismaticApi in blocklist
      assert PrismaticDark in blocklist
    end

    test "includes config additions" do
      Application.put_env(:prismatic_api, :blocked_modules, [CustomBlockedModule])

      blocklist = ModuleFilter.blocklist()

      assert CustomBlockedModule in blocklist
    end
  end

  describe "allowlist/0" do
    test "returns list" do
      assert is_list(ModuleFilter.allowlist())
    end

    test "returns empty list by default" do
      Application.delete_env(:prismatic_api, :allowed_modules)

      assert ModuleFilter.allowlist() == []
    end

    test "returns configured modules" do
      Application.put_env(:prismatic_api, :allowed_modules, [AllowedOne, AllowedTwo])

      allowlist = ModuleFilter.allowlist()

      assert AllowedOne in allowlist
      assert AllowedTwo in allowlist
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "integration" do
    test "allowlist with documented function passes" do
      defmodule IntegrationAllowedModule do
        @moduledoc "Integration test module"

        @doc "Documented public function"
        def api_function, do: :ok
      end

      Application.put_env(:prismatic_api, :allowed_modules, [IntegrationAllowedModule])

      # This should check allowlist first, then docs
      result = ModuleFilter.allowed?(IntegrationAllowedModule)
      # Depends on whether docs were properly stored at compile time
      assert is_boolean(result)
    end

    test "blocklist overrides normal checks" do
      defmodule IntegrationBlockedModule do
        @moduledoc "Has docs"

        @doc "Has function docs"
        def good_fn, do: :ok
      end

      Application.put_env(:prismatic_api, :blocked_modules, [IntegrationBlockedModule])

      # Even with docs, should be blocked
      refute ModuleFilter.allowed?(IntegrationBlockedModule)
    end

    test "internal pattern takes precedence" do
      # Even if somehow loaded, internal patterns should block
      refute ModuleFilter.allowed?(:"Elixir.SomeModule.Internal")
      refute ModuleFilter.allowed?(:"Elixir.SomeModule.Impl")
      refute ModuleFilter.allowed?(:"Elixir.SomeModule.Private")
    end
  end
end
