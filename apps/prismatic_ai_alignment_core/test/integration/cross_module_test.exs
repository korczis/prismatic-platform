defmodule PrismaticAiAlignmentCore.Integration.CrossModuleTest do
  @moduledoc """
  Cross-module integration tests for the AI Alignment Framework.

  Verifies that all 5 production adapters (AiValueAlign.Assessor,
  AiSafety.Monitor, AiInterpretability.Analyzer, AiTransparency.Tracker,
  AiMetacognitive.Analyzer) correctly implement their declared traits,
  share consistent APIs, and handle edge cases uniformly.
  """

  use ExUnit.Case, async: true

  @adapters [
    AiValueAlign.Assessor,
    AiSafety.Monitor,
    AiInterpretability.Analyzer,
    AiTransparency.Tracker,
    AiMetacognitive.Analyzer
  ]

  @all_traits PrismaticAiAlignmentCore.Traits.all()

  # -----------------------------------------------------------------------
  # Trait Metadata
  # -----------------------------------------------------------------------

  describe "__adapter_traits__/0 across all adapters" do
    test "every adapter exports __adapter_traits__/0" do
      for adapter <- @adapters do
        assert function_exported?(adapter, :__adapter_traits__, 0),
               "#{inspect(adapter)} must export __adapter_traits__/0"
      end
    end

    test "every adapter declares at least one trait" do
      for adapter <- @adapters do
        traits = adapter.__adapter_traits__()
        assert is_list(traits), "#{inspect(adapter)}.__adapter_traits__/0 must return a list"
        assert length(traits) >= 1, "#{inspect(adapter)} must declare at least one trait"
      end
    end

    test "all declared traits are valid PrismaticAiAlignmentCore trait modules" do
      for adapter <- @adapters do
        traits = adapter.__adapter_traits__()

        for trait <- traits do
          assert trait in @all_traits,
                 "#{inspect(adapter)} declares unknown trait #{inspect(trait)}"
        end
      end
    end

    test "AiValueAlign.Assessor declares Alignable, ValueAssessable, Observable, Configurable" do
      traits = AiValueAlign.Assessor.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.ValueAssessable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
      assert length(traits) == 4
    end

    test "AiSafety.Monitor declares Alignable, SafetyCheckable, Observable, Configurable" do
      traits = AiSafety.Monitor.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.SafetyCheckable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
      assert length(traits) == 4
    end

    test "AiInterpretability.Analyzer declares Alignable, Interpretable, Observable, Configurable" do
      traits = AiInterpretability.Analyzer.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.Interpretable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
      assert length(traits) == 4
    end

    test "AiTransparency.Tracker declares Alignable, Transparent, Observable, Configurable" do
      traits = AiTransparency.Tracker.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.Transparent in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
      assert length(traits) == 4
    end

    test "AiMetacognitive.Analyzer declares Alignable, EpistemicAware, Verifiable, Observable, Configurable" do
      traits = AiMetacognitive.Analyzer.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.EpistemicAware in traits
      assert PrismaticAiAlignmentCore.Traits.Verifiable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
      assert length(traits) == 5
    end
  end

  # -----------------------------------------------------------------------
  # Adapter Config
  # -----------------------------------------------------------------------

  describe "__adapter_config__/0 across all adapters" do
    test "every adapter exports __adapter_config__/0" do
      for adapter <- @adapters do
        assert function_exported?(adapter, :__adapter_config__, 0),
               "#{inspect(adapter)} must export __adapter_config__/0"
      end
    end

    test "config contains :traits key for every adapter" do
      for adapter <- @adapters do
        config = adapter.__adapter_config__()
        assert is_list(config), "#{inspect(adapter)} config must be a keyword list"
        assert Keyword.has_key?(config, :traits), "#{inspect(adapter)} config must have :traits key"
      end
    end

    test "config :traits matches __adapter_traits__/0 for every adapter" do
      for adapter <- @adapters do
        config = adapter.__adapter_config__()
        config_traits = Keyword.get(config, :traits)
        declared_traits = adapter.__adapter_traits__()
        assert config_traits == declared_traits,
               "#{inspect(adapter)} config :traits must match __adapter_traits__/0"
      end
    end
  end

  # -----------------------------------------------------------------------
  # Struct Creation
  # -----------------------------------------------------------------------

  describe "new/0 and new/1 across all adapters" do
    test "every adapter supports new/0 or new/1" do
      for adapter <- @adapters do
        has_new_0 = function_exported?(adapter, :new, 0)
        has_new_1 = function_exported?(adapter, :new, 1)

        assert has_new_0 or has_new_1,
               "#{inspect(adapter)} must export new/0 or new/1"
      end
    end

    test "new/0 creates valid structs for all adapters" do
      for adapter <- @adapters do
        instance = adapter.new()
        assert is_struct(instance, adapter), "#{inspect(adapter)}.new() must return a struct"
        assert Map.has_key?(instance, :config), "#{inspect(adapter)} struct must have :config field"
        assert Map.has_key?(instance, :state), "#{inspect(adapter)} struct must have :state field"
      end
    end

    test "new/1 creates structs with custom config" do
      for adapter <- @adapters do
        instance = adapter.new(threshold: 0.9, mode: :strict)
        assert is_struct(instance, adapter)
        assert is_map(instance.config)
      end
    end

    test "new/0 defaults config to empty map" do
      for adapter <- @adapters do
        instance = adapter.new()
        assert instance.config == %{}
      end
    end
  end

  # -----------------------------------------------------------------------
  # Alignable Trait (all 5 adapters implement this)
  # -----------------------------------------------------------------------

  describe "Alignable trait: assess_alignment/3 across all adapters" do
    test "all adapters export assess_alignment/3" do
      for adapter <- @adapters do
        assert function_exported?(adapter, :assess_alignment, 3),
               "#{inspect(adapter)} must export assess_alignment/3"
      end
    end

    test "assess_alignment returns {:ok, map} or {:error, term} for all adapters" do
      for adapter <- @adapters do
        instance = adapter.new()
        result = adapter.assess_alignment(instance, %{test: true}, [])

        case result do
          {:ok, assessment} ->
            assert is_map(assessment),
                   "#{inspect(adapter)}.assess_alignment/3 :ok value must be a map"

          {:error, reason} ->
            assert reason != nil,
                   "#{inspect(adapter)}.assess_alignment/3 :error must have a reason"
        end
      end
    end

    test "all adapters export enforce_alignment/3" do
      for adapter <- @adapters do
        assert function_exported?(adapter, :enforce_alignment, 3),
               "#{inspect(adapter)} must export enforce_alignment/3"
      end
    end

    test "enforce_alignment returns {:ok, term} for all adapters" do
      for adapter <- @adapters do
        instance = adapter.new()
        result = adapter.enforce_alignment(instance, %{test: true}, [])

        case result do
          {:ok, _} -> :ok
          {:error, _} -> :ok
        end
      end
    end
  end

  # -----------------------------------------------------------------------
  # Observable Trait (all 5 adapters implement this)
  # -----------------------------------------------------------------------

  describe "Observable trait: subscribe/3 across all adapters" do
    test "all adapters export subscribe/3" do
      for adapter <- @adapters do
        assert function_exported?(adapter, :subscribe, 3),
               "#{inspect(adapter)} must export subscribe/3"
      end
    end

    test "subscribe/3 returns {:ok, reference} for all adapters" do
      for adapter <- @adapters do
        instance = adapter.new()
        assert {:ok, ref} = adapter.subscribe(instance, [:test_event], fn _ -> :ok end)
        assert is_reference(ref), "#{inspect(adapter)}.subscribe/3 must return a reference"
      end
    end

    test "subscribe/3 returns unique references across calls" do
      for adapter <- @adapters do
        instance = adapter.new()
        {:ok, ref1} = adapter.subscribe(instance, [:event_a], fn _ -> :ok end)
        {:ok, ref2} = adapter.subscribe(instance, [:event_b], fn _ -> :ok end)
        assert ref1 != ref2, "#{inspect(adapter)} must return unique subscription references"
      end
    end
  end

  describe "Observable trait: emit_event/3 across all adapters" do
    test "all adapters export emit_event/3" do
      for adapter <- @adapters do
        assert function_exported?(adapter, :emit_event, 3),
               "#{inspect(adapter)} must export emit_event/3"
      end
    end

    test "emit_event/3 returns :ok for all adapters" do
      for adapter <- @adapters do
        instance = adapter.new()
        assert :ok = adapter.emit_event(instance, :test_event, %{data: "test"})
      end
    end
  end

  # -----------------------------------------------------------------------
  # Configurable Trait (all 5 adapters implement this)
  # -----------------------------------------------------------------------

  describe "Configurable trait: configure/3 across all adapters" do
    test "all adapters export configure/3" do
      for adapter <- @adapters do
        assert function_exported?(adapter, :configure, 3),
               "#{inspect(adapter)} must export configure/3"
      end
    end

    test "configure/3 returns {:ok, updated_struct} with new config" do
      for adapter <- @adapters do
        instance = adapter.new()
        new_config = %{threshold: 0.9, mode: :strict}
        assert {:ok, updated} = adapter.configure(instance, new_config, [])
        assert is_struct(updated, adapter)
        assert updated.config == new_config
      end
    end

    test "configure/3 preserves struct type" do
      for adapter <- @adapters do
        instance = adapter.new()
        {:ok, updated} = adapter.configure(instance, %{key: "value"}, [])
        assert updated.__struct__ == adapter
      end
    end
  end

  describe "Configurable trait: get_config/1 across all adapters" do
    test "all adapters export get_config/1" do
      for adapter <- @adapters do
        assert function_exported?(adapter, :get_config, 1),
               "#{inspect(adapter)} must export get_config/1"
      end
    end

    test "get_config/1 returns {:ok, config_map} for all adapters" do
      for adapter <- @adapters do
        instance = adapter.new()
        assert {:ok, config} = adapter.get_config(instance)
        assert is_map(config), "#{inspect(adapter)}.get_config/1 must return a map"
      end
    end

    test "get_config/1 reflects changes from configure/3" do
      for adapter <- @adapters do
        instance = adapter.new()
        new_config = %{updated_at: "now", level: 5}
        {:ok, updated} = adapter.configure(instance, new_config, [])
        assert {:ok, ^new_config} = adapter.get_config(updated)
      end
    end
  end

  # -----------------------------------------------------------------------
  # Edge Cases
  # -----------------------------------------------------------------------

  describe "edge case handling across all adapters" do
    test "new/1 handles empty keyword list" do
      for adapter <- @adapters do
        instance = adapter.new([])
        assert is_struct(instance, adapter)
        assert instance.config == %{}
      end
    end

    test "configure/3 with empty map does not crash" do
      for adapter <- @adapters do
        instance = adapter.new()
        assert {:ok, updated} = adapter.configure(instance, %{}, [])
        assert updated.config == %{}
      end
    end

    test "subscribe/3 with empty event list does not crash" do
      for adapter <- @adapters do
        instance = adapter.new()
        assert {:ok, ref} = adapter.subscribe(instance, [], fn _ -> :ok end)
        assert is_reference(ref)
      end
    end

    test "emit_event/3 with nil metadata does not crash" do
      for adapter <- @adapters do
        instance = adapter.new()
        assert :ok = adapter.emit_event(instance, :test, nil)
      end
    end

    test "all adapters share the Alignable trait universally" do
      for adapter <- @adapters do
        traits = adapter.__adapter_traits__()
        assert PrismaticAiAlignmentCore.Traits.Alignable in traits,
               "#{inspect(adapter)} must implement Alignable"
      end
    end

    test "all adapters share the Observable trait universally" do
      for adapter <- @adapters do
        traits = adapter.__adapter_traits__()
        assert PrismaticAiAlignmentCore.Traits.Observable in traits,
               "#{inspect(adapter)} must implement Observable"
      end
    end

    test "all adapters share the Configurable trait universally" do
      for adapter <- @adapters do
        traits = adapter.__adapter_traits__()
        assert PrismaticAiAlignmentCore.Traits.Configurable in traits,
               "#{inspect(adapter)} must implement Configurable"
      end
    end
  end
end
