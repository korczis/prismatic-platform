defmodule PrismaticCer.BeneficialOwnershipIsirFailureTest do
  @moduledoc """
  Regression tests for #2116 review finding: a failed ISIR deep-parsing query
  must stay a failure. It used to come back as `{:ok, []}`, which counted as
  a successful source, disarmed the `:all_sources_failed` guard, listed
  `:isir_deep` as a verification source and marked the result verified.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.BeneficialOwnership

  @ico "12345678"

  defp all_registries_failing do
    %{
      tax_authority: {:error, :timeout},
      justice: {:error, :econnrefused},
      commercial_register: {:error, :timeout},
      rejstrik_firem: {:error, :nxdomain},
      ares: {:error, :timeout},
      ebr: {:error, :timeout}
    }
  end

  defp start_time, do: System.monotonic_time(:millisecond)

  describe "isir_deep_source_result/1" do
    test "keeps an adapter error as an error" do
      assert BeneficialOwnership.isir_deep_source_result({:error, :circuit_open}) ==
               {:error, :circuit_open}
    end

    test "keeps a timeout distinguishable from other failures" do
      assert BeneficialOwnership.isir_deep_source_result({:error, :timeout}) ==
               {:error, :timeout}
    end

    test "rejects a result that is not an {:ok, _} or {:error, _} tuple" do
      assert {:error, {:unexpected_result, :garbage}} =
               BeneficialOwnership.isir_deep_source_result(:garbage)
    end

    test "formats owners from a successful parse (positive control)" do
      data = %{beneficial_owners: [%{name: "Jan Novák", ownership_percentage: 60.0}]}

      assert {:ok, [owner]} = BeneficialOwnership.isir_deep_source_result({:ok, data})
      assert owner.source == :isir_deep
      assert owner.name == "jan novak"
    end
  end

  describe "assemble_result/4 with a failed ISIR deep query" do
    test "every source failing, ISIR included, is :all_sources_failed" do
      isir = BeneficialOwnership.isir_deep_source_result({:error, :circuit_open})
      source_results = Map.put(all_registries_failing(), :isir_deep, isir)

      assert BeneficialOwnership.assemble_result(source_results, @ico, start_time()) ==
               {:error, :all_sources_failed}
    end

    test "a failed ISIR query is neither a verification source nor a success" do
      isir = BeneficialOwnership.isir_deep_source_result({:error, :timeout})

      source_results =
        all_registries_failing()
        |> Map.put(:ares, {:ok, []})
        |> Map.put(:isir_deep, isir)

      assert {:ok, result} =
               BeneficialOwnership.assemble_result(source_results, @ico, start_time())

      refute :isir_deep in result.verification_sources
      assert result.verification_sources == [:ares]
      assert result.metadata.source_results.isir_deep == :timeout
      refute result.verified
    end

    test "a successful ISIR parse still counts as a verification source" do
      data = %{beneficial_owners: [%{name: "Jan Novák", ownership_percentage: 60.0}]}
      isir = BeneficialOwnership.isir_deep_source_result({:ok, data})
      source_results = Map.put(all_registries_failing(), :isir_deep, isir)

      assert {:ok, result} =
               BeneficialOwnership.assemble_result(source_results, @ico, start_time())

      assert result.verification_sources == [:isir_deep]
      assert result.metadata.source_results.isir_deep == :success
    end
  end
end
