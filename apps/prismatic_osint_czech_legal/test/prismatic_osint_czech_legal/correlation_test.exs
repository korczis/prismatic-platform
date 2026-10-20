defmodule PrismaticOsintCzechLegal.CorrelationTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCzechLegal.Correlation

  describe "correlate_results/1" do
    test "correlates results by IČO" do
      results = %{
        commercial_register: [%{ico: "12345678", company_name: "ACME s.r.o."}],
        isir: [%{debtor_ico: "12345678", debtor_name: "ACME s.r.o."}]
      }

      {:ok, correlated} = Correlation.correlate_results(results)

      assert is_list(correlated)
      assert correlated != []

      first = List.first(correlated)
      assert first.ico == "12345678"
      assert first.entity_type == :company
      assert is_map(first.sources)
    end

    test "handles empty results" do
      {:ok, correlated} = Correlation.correlate_results(%{})
      assert correlated == []
    end
  end

  describe "correlate_all/1" do
    # GitLab #2123: records without `:data` (the court and executor ones here) raised KeyError
    # on `record.data`.
    test "performs comprehensive correlation" do
      results = %{
        commercial_register: [%{ico: "12345678", company_name: "ACME"}],
        court_cases: [%{name: "Jan Novák", role: "plaintiff"}],
        executors: [%{debtor_name: "Jan Novák"}]
      }

      {:ok, correlated} = Correlation.correlate_all(results)

      assert [company, person] = correlated
      assert %{ico: "12345678", entity_type: :company} = company
      assert %{name: "jan novák", entity_type: :person} = person
      assert Map.keys(person.sources) |> Enum.sort() == [:court_cases, :executors]
    end
  end
end
