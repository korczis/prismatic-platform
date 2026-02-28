defmodule Prismatic.Metaprogramming.APITest do
  use ExUnit.Case, async: true

  alias Prismatic.Metaprogramming.API

  describe "list_macro_systems/0" do
    test "returns list of macro systems" do
      systems = API.list_macro_systems()

      assert is_list(systems)
      assert :storage_adapter in systems
      assert :trait_behaviour in systems
      assert :agent_behaviour in systems
      assert :distribution_behaviour in systems
      assert :level_behaviour in systems
    end
  end

  describe "get_macro_system/1" do
    test "returns info for storage_adapter" do
      info = API.get_macro_system(:storage_adapter)

      assert info.module == PrismaticStorageCore.Adapter
      assert is_binary(info.description)
      assert :traits in info.options
      assert :__adapter_traits__ in info.generated
      assert is_binary(info.example)
    end

    test "returns info for trait_behaviour" do
      info = API.get_macro_system(:trait_behaviour)

      assert info.module == PrismaticTraits.TraitBehaviour
      assert :trait_type in info.options
      assert :category in info.options
      assert :base_strength in info.options
      assert :__trait_info__ in info.generated
    end

    test "returns info for agent_behaviour" do
      info = API.get_macro_system(:agent_behaviour)

      assert info.module == PrismaticCore.Behaviour.Agent
      assert :coordinate in info.generated
      assert :start_link in info.callbacks
      assert :handle_task in info.callbacks
    end

    test "returns info for distribution_behaviour" do
      info = API.get_macro_system(:distribution_behaviour)

      assert info.module == PrismaticMonteCarlo.Core.Behaviours.Distribution
      assert :log_pdf in info.generated
      assert :sample_n in info.generated
      assert :new in info.callbacks
      assert :sample in info.callbacks
    end

    test "returns nil for unknown system" do
      assert API.get_macro_system(:unknown_system) == nil
    end
  end

  describe "list_dsl_systems/0" do
    test "returns list of DSL systems" do
      systems = API.list_dsl_systems()

      assert is_list(systems)
      assert :pipeline_dsl in systems
      assert :evolution_dsl in systems
      assert :prompt_dsl in systems
      assert :broadway_pipeline in systems
      assert :flow_integration in systems
    end
  end

  describe "get_dsl_system/1" do
    test "returns info for pipeline_dsl" do
      info = API.get_dsl_system(:pipeline_dsl)

      assert info.module == PrismaticMycelialNx.Meta.PipelineDSL
      assert :pipeline in info.macros
      assert :producer in info.macros
      assert :processor in info.macros
      assert :consumer in info.macros
      assert :start_pipeline in info.generated
      assert :list_pipelines in info.generated
    end

    test "returns info for evolution_dsl" do
      info = API.get_dsl_system(:evolution_dsl)

      assert info.module == PrismaticMycelialNx.Evolution.DSL
      assert :evolution in info.macros
      assert :step in info.macros
      assert :parallel in info.macros
      assert :__evolutions__ in info.generated
      assert :execute in info.generated
    end

    test "returns info for prompt_dsl" do
      info = API.get_dsl_system(:prompt_dsl)

      assert info.module == Prismatic.Prompts.DSL
      assert :defprompt in info.macros
      assert :list_prompts in info.generated
      assert :get_prompt in info.generated
    end

    test "returns info for broadway_pipeline" do
      info = API.get_dsl_system(:broadway_pipeline)

      assert info.module == PrismaticMycelialNx.Broadway.Pipeline
      assert :name in info.options
      assert :processors in info.options
      assert :batchers in info.options
      assert :start_link in info.generated
    end

    test "returns nil for unknown system" do
      assert API.get_dsl_system(:unknown_dsl) == nil
    end
  end

  describe "list_testing_systems/0" do
    test "returns list of testing systems" do
      systems = API.list_testing_systems()

      assert is_list(systems)
      assert :contract_test in systems
      assert :module_contract_test in systems
      assert :crdt_property_test in systems
      assert :adapter_property_test in systems
    end
  end

  describe "get_testing_system/1" do
    test "returns info for contract_test" do
      info = API.get_testing_system(:contract_test)

      assert info.module == PrismaticStorageCore.ContractTest
      assert :adapter_module in info.options
      assert :traits in info.options
      assert :storable in info.generated_tests
      assert :queryable in info.generated_tests
    end

    test "returns info for module_contract_test" do
      info = API.get_testing_system(:module_contract_test)

      assert info.module == PrismaticMycelialNx.Testing.Macros.ContractTest
      assert :module in info.options
      assert :required_functions in info.options
      assert :behaviours in info.options
    end

    test "returns nil for unknown system" do
      assert API.get_testing_system(:unknown_test) == nil
    end
  end

  describe "macro_module/1" do
    test "returns module for known macro system" do
      assert API.macro_module(:storage_adapter) == PrismaticStorageCore.Adapter
      assert API.macro_module(:trait_behaviour) == PrismaticTraits.TraitBehaviour
      assert API.macro_module(:agent_behaviour) == PrismaticCore.Behaviour.Agent
    end

    test "returns nil for unknown macro system" do
      assert API.macro_module(:unknown) == nil
    end
  end

  describe "stats/0" do
    test "returns framework statistics" do
      stats = API.stats()

      assert is_map(stats)
      assert stats.macro_systems >= 5
      assert stats.dsl_systems >= 5
      assert stats.testing_systems >= 4
      assert stats.total == stats.macro_systems + stats.dsl_systems + stats.testing_systems
    end
  end

  describe "introspect/1" do
    test "introspects a module with behaviours" do
      result = API.introspect(GenServer)

      assert is_map(result)
      assert result.module == GenServer
      assert is_list(result.behaviours)
      assert is_list(result.generated_functions)
    end

    test "introspects Enum module" do
      result = API.introspect(Enum)

      assert result.module == Enum
      assert is_list(result.behaviours)
      assert is_map(result.attributes)
    end
  end

  describe "uses_macro_system?/2" do
    test "returns false for modules not using macro systems" do
      refute API.uses_macro_system?(Enum, :storage_adapter)
      refute API.uses_macro_system?(GenServer, :trait_behaviour)
    end
  end
end
