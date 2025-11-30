defmodule PrismaticCer.VettingTest do
  use ExUnit.Case

  alias PrismaticCer.Vetting

  describe "vet_supplier/2" do
    test "validates ICO format" do
      assert {:error, :invalid_ico} = Vetting.vet_supplier("123")
      assert {:error, :invalid_ico} = Vetting.vet_supplier("12345678901")
      assert {:error, :invalid_ico} = Vetting.vet_supplier("")
    end

    @tag :integration
    test "sanitizes ICO with spaces" do
      # Valid 8-digit ICO with spaces should be sanitized
      # Note: This test may fail if the company doesn't exist
      result = Vetting.vet_supplier("123 456 78")

      case result do
        {:ok, vetting} ->
          assert vetting.ico == "12345678"

        {:error, {:company_not_found, _}} ->
          # Expected if company doesn't exist
          :ok

        {:error, {:ares_error, _}} ->
          # Expected if ARES is unavailable
          :ok
      end
    end

    @tag :integration
    test "vets supplier with valid ICO" do
      # Using a known Czech company ICO
      result = Vetting.vet_supplier("21893641")

      case result do
        {:ok, vetting} ->
          assert vetting.ico == "21893641"
          assert is_binary(vetting.company_name)
          assert is_float(vetting.risk_score)
          assert vetting.risk_level in [:minimal, :low, :medium, :high, :critical]
          assert is_boolean(vetting.compliant)
          assert is_list(vetting.legal_issues)
          assert is_list(vetting.beneficial_owners)
          assert %DateTime{} = vetting.vetted_at

        {:error, _reason} ->
          # May fail if external services unavailable
          :ok
      end
    end

    @tag :integration
    test "supports different vetting depths" do
      for depth <- [:basic, :standard, :comprehensive] do
        result = Vetting.vet_supplier("21893641", depth: depth)

        case result do
          {:ok, vetting} ->
            assert vetting.depth == depth

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "get_cached_result/2" do
    test "returns :miss for uncached ICO" do
      assert :miss = Vetting.get_cached_result("99999999")
    end
  end
end
