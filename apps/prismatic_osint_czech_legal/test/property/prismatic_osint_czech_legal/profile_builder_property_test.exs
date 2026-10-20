defmodule PrismaticOsintCzechLegal.ProfileBuilderPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintCzechLegal.ProfileBuilder.

  A source the data does not carry (absent or `nil`) was not read: its proceedings are `nil`
  and it is listed in `:sources_not_checked` (GitLab #2123). The old properties fed any term,
  which the `is_map/1` guards reject, and failed on every run.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintCzechLegal.ProfileBuilder

  @proceedings [isir: :insolvency, court_cases: :court_cases, executors: :executions]
  @risk_sources [:isir, :executors, :court_cases]

  defp record do
    StreamData.one_of([
      StreamData.fixed_map(%{status: StreamData.member_of(["active", "concluded"])}),
      StreamData.constant(%{data: %{status: "active"}}),
      StreamData.constant(%{})
    ])
  end

  defp commercial do
    StreamData.one_of([
      StreamData.constant(nil),
      StreamData.fixed_map(%{ico: StreamData.constant("12345678")}),
      StreamData.list_of(StreamData.constant(%{data: %{company_name: "ACME"}}), max_length: 2)
    ])
  end

  defp source_data do
    StreamData.one_of([StreamData.constant(nil), StreamData.list_of(record(), max_length: 4)])
  end

  defp without_nils(map), do: Map.reject(map, fn {_key, value} -> is_nil(value) end)

  @tag :property
  property "build_comprehensive_profile/1 never reports an unread source as empty" do
    check all(
            data <-
              StreamData.fixed_map(%{
                commercial_register: commercial(),
                isir: source_data(),
                court_cases: source_data(),
                executors: source_data()
              }),
            drop_nils? <- StreamData.boolean()
          ) do
      data = if drop_nils?, do: without_nils(data), else: data

      assert {:ok, profile} = ProfileBuilder.build_comprehensive_profile(data)

      for {source, key} <- @proceedings do
        unread? = is_nil(Map.get(data, source))
        assert is_nil(profile.legal_proceedings[key]) == unread?
        listed? = source in profile.sources_not_checked
        assert listed? == unread?
      end

      unassessed? = profile.risk_assessment.level == :unassessed
      assert unassessed? == (profile.sources_not_checked != [])
    end
  end

  @tag :property
  property "build_company_profile/1 scores only when every risk source was read" do
    check all(
            sources <-
              StreamData.fixed_map(%{
                commercial_register: source_data(),
                isir: source_data(),
                court_cases: source_data(),
                executors: source_data()
              }),
            listed <- StreamData.list_of(StreamData.member_of(@risk_sources), max_length: 1)
          ) do
      correlated = %{
        ico: "12345678",
        entity_type: :company,
        sources: sources,
        sources_not_checked: listed,
        correlation_strength: 0.5
      }

      assert {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      risk_unread = Enum.filter(@risk_sources, &(is_nil(Map.get(sources, &1)) or &1 in listed))

      assert is_nil(profile.risk_score) == (risk_unread != [])
      assert profile.risk_score_floor >= 0.0 and profile.risk_score_floor <= 1.0
      assert Enum.all?(risk_unread, &(&1 in profile.sources_not_checked))

      if :court_cases in risk_unread, do: refute(:court_cases in profile.flags)
    end
  end
end
