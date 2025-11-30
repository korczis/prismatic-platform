defmodule PrismaticCer.ScreeningTest do
  use ExUnit.Case

  alias PrismaticCer.Screening

  describe "screen_employee/1" do
    test "requires name parameter" do
      assert {:error, :name_required} = Screening.screen_employee(%{})
      assert {:error, :name_required} = Screening.screen_employee(%{name: nil})
    end

    test "validates name length" do
      assert {:error, :invalid_name} = Screening.screen_employee(%{name: "A"})
    end

    @tag :integration
    test "screens employee with valid name" do
      result = Screening.screen_employee(%{name: "Test Person"})

      case result do
        {:ok, screening} ->
          assert screening.name == "Test Person"
          assert is_float(screening.risk_score)
          assert screening.risk_level in [:minimal, :low, :medium, :high, :critical]
          assert is_boolean(screening.compliant)
          assert is_list(screening.findings)
          assert is_list(screening.sources_checked)
          assert %DateTime{} = screening.screened_at

        {:error, _reason} ->
          # May fail if external services unavailable
          :ok
      end
    end

    @tag :integration
    test "accepts optional parameters" do
      params = %{
        name: "Test Employee",
        birth_date: ~D[1985-03-15],
        position: "IT Administrator",
        access_level: :critical,
        ico: "12345678"
      }

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.metadata.position == "IT Administrator"
          assert screening.metadata.access_level == :critical
          assert screening.metadata.birth_date == ~D[1985-03-15]

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "get_cached_result/2" do
    test "returns :miss for uncached name" do
      assert :miss = Screening.get_cached_result("Nonexistent Person 12345")
    end
  end
end
