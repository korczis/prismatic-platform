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

    # GitLab #2123: a source the data does not carry was never read. It used to come out as
    # `[]` ("searched, none found") and score as clean.
    test "a missing source is not checked, never empty" do
      data = %{
        commercial_register: %{ico: "12345678", company_name: "ACME"}
      }

      {:ok, profile} = ProfileBuilder.build_comprehensive_profile(data)

      assert profile.ico == "12345678"
      assert profile.legal_proceedings.insolvency == nil
      assert profile.legal_proceedings.court_cases == nil
      assert profile.legal_proceedings.executions == nil
      assert profile.sources_not_checked == [:isir, :court_cases, :executors]
      assert profile.risk_assessment.level == :unassessed
      assert profile.risk_assessment.score == nil
    end

    test "positive control: a source that answered with no records is empty, not nil" do
      data = %{
        commercial_register: %{ico: "12345678", company_name: "ACME"},
        isir: [],
        court_cases: [],
        executors: []
      }

      {:ok, profile} = ProfileBuilder.build_comprehensive_profile(data)

      assert profile.legal_proceedings == %{insolvency: [], court_cases: [], executions: []}
      assert profile.sources_not_checked == []
      assert profile.risk_assessment.level == :minimal
    end

    # GitLab #2123: `extract_name/1` read `commercial.data` and raised KeyError for a record
    # with neither `:company_name` nor `:data`.
    test "a commercial record without a name or :data gives a nil name" do
      data = %{commercial_register: %{ico: "12345678"}, isir: [], court_cases: [], executors: []}

      {:ok, profile} = ProfileBuilder.build_comprehensive_profile(data)

      assert profile.ico == "12345678"
      assert profile.name == nil
    end

    test "the name and IČO are read from a record's :data" do
      data = %{
        commercial_register: [%{data: %{ico: "12345678", company_name: "ACME s.r.o."}}],
        isir: [],
        court_cases: [],
        executors: []
      }

      {:ok, profile} = ProfileBuilder.build_comprehensive_profile(data)

      assert {profile.ico, profile.name} == {"12345678", "ACME s.r.o."}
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
          isir: [%{status: "active"}],
          court_cases: [],
          executors: []
        },
        correlation_strength: 0.85
      }

      {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      assert profile.ico == "12345678"
      assert profile.entity_type == :company
      assert profile.risk_score == 0.3
      assert profile.sources_not_checked == []
      assert profile.flags == [:active_insolvency]
    end

    # GitLab #2123: an absent source added nothing, so the quick risk of a profile whose
    # court and enforcement sources were never read looked like a clean 0.3.
    test "an unread source makes the risk score unknown and is listed" do
      correlated = %{
        ico: "12345678",
        entity_type: :company,
        sources: %{commercial_register: [%{}], isir: [%{status: "active"}], executors: nil},
        sources_not_checked: [:executors],
        correlation_strength: 0.5
      }

      {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      assert profile.risk_score == nil
      assert profile.risk_score_floor == 0.3
      assert profile.sources_not_checked == [:executors, :court_cases]
    end

    # `sources.court_cases != []` was true for nil, so an unread source raised the
    # `:court_cases` and `:past_insolvency` flags.
    test "an unread source raises no flag" do
      correlated = %{
        ico: "12345678",
        entity_type: :company,
        sources: %{commercial_register: [%{}], isir: nil, court_cases: nil, executors: nil},
        correlation_strength: 0.25
      }

      {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      assert profile.flags == []
      assert profile.risk_score == nil
      assert profile.risk_score_floor == 0.0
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

    # GitLab #2123: only "active", "probíhá" and "aktivní" counted as active, so a declared
    # bankruptcy was flagged `:past_insolvency`.
    test "a real ISIR state gives the flag of the proceeding it names" do
      for {state, flag} <- [
            {"Prohlášený konkurs", :active_insolvency},
            {"ukončeno", :past_insolvency},
            {"Obživlá věc", :unclassified_insolvency}
          ] do
        correlated = %{
          ico: "12345678",
          sources: %{commercial_register: [%{}], isir: [%{data: %{status: state}}]}
        }

        {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

        insolvency_flags =
          Enum.filter(
            profile.flags,
            &(&1 in [:active_insolvency, :past_insolvency, :unclassified_insolvency])
          )

        assert insolvency_flags == [flag], "#{state}: #{inspect(profile.flags)}"
      end
    end

    test "a single ISIR record that is not in a list is flagged like the risk scores it" do
      correlated = %{
        ico: "12345678",
        sources: %{commercial_register: [%{}], isir: %{data: %{status: "Prohlášený konkurs"}}}
      }

      {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      assert :active_insolvency in profile.flags
    end

    test "a single enforcement record that is not in a list is flagged like the risk scores it" do
      correlated = %{
        ico: "12345678",
        sources: %{commercial_register: [%{}], executors: %{status: "active"}}
      }

      {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      assert :active_execution in profile.flags
    end

    test "an empty register answer is flagged :not_in_register" do
      correlated = %{ico: "12345678", sources: %{commercial_register: [], isir: []}}

      {:ok, profile} = ProfileBuilder.build_company_profile(correlated)

      assert profile.flags == [:not_in_register]
    end
  end
end
