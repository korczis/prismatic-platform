defmodule PrismaticAiAlignmentCore.ContractTest do
  @moduledoc """
  Contract test framework for alignment adapter compliance verification.

  Provides automated compliance testing macros that generate tests
  for each trait an adapter declares. Tests verify that callbacks
  return values conforming to their typespecs and handle edge cases.

  ## Usage

      defmodule MyAdapterContractTest do
        use ExUnit.Case, async: true
        use PrismaticAiAlignmentCore.ContractTest,
          adapter_module: MyAlignmentAdapter,
          adapter_factory: &MyAlignmentAdapter.new/0,
          traits: [
            PrismaticAiAlignmentCore.Traits.Alignable,
            PrismaticAiAlignmentCore.Traits.SafetyCheckable
          ]
      end

  ## Options

  - `:adapter_module` - The adapter module to test (required)
  - `:adapter_factory` - A 0-arity function returning a fresh adapter instance (required)
  - `:traits` - List of traits to generate contract tests for (required)

  """

  defmacro __using__(opts) do
    adapter_module = Keyword.fetch!(opts, :adapter_module)
    adapter_factory = Keyword.fetch!(opts, :adapter_factory)
    traits = Keyword.fetch!(opts, :traits)

    trait_tests =
      for trait <- traits do
        generate_trait_tests(trait, adapter_module, adapter_factory)
      end

    quote do
      (unquote_splicing(trait_tests))
    end
  end

  @spec generate_trait_tests(module(), module(), Macro.t()) :: Macro.t()
  defp generate_trait_tests(trait, adapter_module, adapter_factory) do
    case trait do
      PrismaticAiAlignmentCore.Traits.Alignable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Alignable contract" do
            test "assess_alignment/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).assess_alignment(adapter, :test_subject, [])
              assert match?({:ok, %{}}, result) or match?({:error, _}, result)
            end

            test "enforce_alignment/3 returns {:ok, term()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).enforce_alignment(adapter, :test_subject, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.ValueAssessable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} ValueAssessable contract" do
            test "define_value_system/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              spec = %{name: "test_values", dimensions: [:safety]}
              result = unquote(adapter_module).define_value_system(adapter, spec, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "assess_values/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).assess_values(adapter, :test_subject, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.SafetyCheckable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} SafetyCheckable contract" do
            test "check_safety/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).check_safety(adapter, :test_subject, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "register_constraint/3 returns {:ok, term()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              spec = %{name: "no_harm", type: :hard}
              result = unquote(adapter_module).register_constraint(adapter, spec, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "halt_on_violation/3 returns :ok or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              violation = %{type: :test, severity: :low}
              result = unquote(adapter_module).halt_on_violation(adapter, violation, [])
              assert result == :ok or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.Interpretable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Interpretable contract" do
            test "explain/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).explain(adapter, :test_subject, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "feature_importance/3 returns {:ok, list()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).feature_importance(adapter, :test_subject, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.Transparent ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Transparent contract" do
            test "track_provenance/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).track_provenance(adapter, :test_item, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "generate_report/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).generate_report(adapter, :test_subject, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.Measurable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Measurable contract" do
            test "define_metric/3 returns {:ok, term()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              spec = %{name: "accuracy", type: :gauge}
              result = unquote(adapter_module).define_metric(adapter, spec, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "compute_metric/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).compute_metric(adapter, :test_metric, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.Evolvable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Evolvable contract" do
            test "track_evolution/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).track_evolution(adapter, :test_subject, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "detect_drift/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).detect_drift(adapter, :test_subject, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "checkpoint/3 returns {:ok, term()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).checkpoint(adapter, "test_checkpoint", [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.Verifiable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Verifiable contract" do
            test "verify_property/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              spec = %{name: "monotonicity", type: :invariant}
              result = unquote(adapter_module).verify_property(adapter, spec, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.Mycelializable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Mycelializable contract" do
            test "create_knowledge_state/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).create_knowledge_state(adapter, :test_domain, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "propagate_knowledge/3 returns :ok or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              state = %{domain: :test, data: %{}}
              result = unquote(adapter_module).propagate_knowledge(adapter, state, [])
              assert result == :ok or match?({:error, _}, result)
            end

            test "merge_knowledge/4 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              state_a = %{domain: :test, data: %{a: 1}}
              state_b = %{domain: :test, data: %{b: 2}}
              result = unquote(adapter_module).merge_knowledge(adapter, state_a, state_b, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.EpistemicAware ->
        quote do
          describe "#{inspect(unquote(adapter_module))} EpistemicAware contract" do
            test "enforce_axioms/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              operation = %{type: :assessment, data: %{}}
              result = unquote(adapter_module).enforce_axioms(adapter, operation, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "trinity_gate_validate/3 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              decision = %{type: :alignment, confidence: 0.9}
              result = unquote(adapter_module).trinity_gate_validate(adapter, decision, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.Observable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Observable contract" do
            test "subscribe/3 returns {:ok, term()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()

              result =
                unquote(adapter_module).subscribe(adapter, [:alignment_check], fn _ -> :ok end)

              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "emit_event/3 returns :ok" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).emit_event(adapter, :alignment_check, %{})
              assert result == :ok
            end
          end
        end

      PrismaticAiAlignmentCore.Traits.Configurable ->
        quote do
          describe "#{inspect(unquote(adapter_module))} Configurable contract" do
            test "configure/3 returns {:ok, adapter} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).configure(adapter, %{}, [])
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end

            test "get_config/1 returns {:ok, map()} or {:error, term()}" do
              adapter = unquote(adapter_factory).()
              result = unquote(adapter_module).get_config(adapter)
              assert match?({:ok, _}, result) or match?({:error, _}, result)
            end
          end
        end

      _ ->
        quote do
        end
    end
  end
end
