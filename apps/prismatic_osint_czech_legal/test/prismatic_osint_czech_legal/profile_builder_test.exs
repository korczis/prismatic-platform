defmodule PrismaticOsintCzechLegal.ProfileBuilderTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCzechLegal.ProfileBuilder

  describe "build_comprehensive_profile/1" do
    test "builds profile from all sources" do
      data = %{
        commercial_register: %{
          ico: "12345678",
          company_name: "ACME s.r.o.",
          registration_date: ~D[2020-01-15]
        },
        isir: [%{filing_date: ~D[2023-05-10], status: "active"}],
        court_cases: [%{filing_date: ~D[2022-03-20]}],
        executors: [%{start_date: ~D[2023-01-05], status: "active"}]
      }

      {:ok, profile} = ProfileBuilder.build_comprehensive_profile(data)

      assert profile.ico == "12345678"
      assert profile.name == "ACME s.r.o."
      assert is_map(profile.basic_info)
      assert is_map(profile.legal_proceedings)
      assert is_map(profile.risk_assessment)
      assert is_list(profile.timeline)
      assert %DateTime{} = profile.last_updated
    end

    test "handles missing sources gracefully" do
      data = %{
        commercial_register: %{ico: "12345678", company_name: "ACME"}
      }

      {:ok, profile} = ProfileBuilder.build_comprehensive_profile(data)

      assert profile.ico == "12345678"
      assert profile.legal_proceedings.insolvency == []
      assert profile.legal_proceedings.court_cases == []
      assert profile.legal_proceedings.executions == []
    end

    test "builds timeline from events" do
      data = %{
        commercial_register: %{
          ico: "12345678",
          registration_date: ~D[2020-01-15]
        },
        isir: [%{filing_date: ~D[2023-05-10]}],
        court_cases: [%{filing_date: ~D[2022-03-20]}],
        executors: [%{start_date: ~D[2023-01-05]}]
      }

      {:ok, profile} = ProfileBuilder.build_comprehensive_profile(data)

      assert length(profile.timeline) == 4
      # Timeline should be sorted by date descending
      dates = Enum.map(profile.timeline, & &1.date)
      assert dates == Enum.sort(dates, {:desc, Date})
    end
  end

  describe "build_company_profile/1" do
    test "builds profile from correlated data" do
      correlated = %{
        ico: "12345678",
        entity_type: :company,
        sources: %{
          commercial_register: [%{}],
          isir: [%{status: "active"}]
        },
        correlation_strength: 0.85
      }

      {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      assert profile.ico == "12345678"
      assert profile.entity_type == :company
      assert is_float(profile.risk_score)
      assert is_list(profile.flags)
    end

    test "extracts flags correctly" do
      correlated = %{
        ico: "12345678",
        entity_type: :company,
        sources: %{
          isir: [%{status: "active"}],
          executors: [%{status: "concluded"}],
          court_cases: [%{}]
        },
        correlation_strength: 0.9
      }

      {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      assert :active_insolvency in profile.flags
      assert :court_cases in profile.flags
    end
  end
end
