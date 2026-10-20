defmodule PrismaticOsintCzechLegal.RiskAssessmentPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintCzechLegal.RiskAssessment.

  A source is unread when its key is absent or `nil`, or when it is listed in `:not_checked`;
  while any source is unread the score is `nil` and the level `:unassessed` (GitLab #2123).
  The old property fed any term, which the `is_map/1` guard rejects, and failed on every run.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintCzechLegal.RiskAssessment

  @sources [:isir, :court_cases, :executors, :commercial_register]

  # Real ISIR states the adapter passes through unchanged, besides its normalised ones.
  @isir_states ["Prohlášený konkurs", "Před rozhodnutím o úpadku", "Obživlá věc", "pending"]

  # Factors that mark read data that could not be classified.
  @review_factors [:unclassified_insolvency, :unknown_status, :not_in_register]

  defp record do
    StreamData.one_of([
      StreamData.fixed_map(%{
        status: StreamData.member_of(["active", "concluded", "inactive" | @isir_states])
      }),
      StreamData.fixed_map(%{
        data: StreamData.fixed_map(%{status: StreamData.member_of(["aktivní", "ukončeno"])})
      }),
      StreamData.constant(%{})
    ])
  end

  defp source_data do
    StreamData.one_of([StreamData.constant(nil), StreamData.list_of(record(), max_length: 6)])
  end

  defp profile do
    StreamData.bind(
      StreamData.fixed_map(%{
        isir: source_data(),
        court_cases: source_data(),
        executors: source_data(),
        commercial_register: source_data(),
        not_checked: StreamData.list_of(StreamData.member_of(@sources), max_length: 2)
      }),
      fn profile ->
        # Half of the profiles carry an unread source as an absent key instead of nil.
        absent = Map.reject(profile, fn {_key, value} -> is_nil(value) end)
        StreamData.member_of([profile, absent])
      end
    )
  end

  @tag :property
  property "an unread source is listed and leaves the score unknown" do
    check all(profile <- profile()) do
      assert {:ok, risk} = RiskAssessment.calculate(profile)

      unread =
        for source <- @sources,
            is_nil(Map.get(profile, source)) or source in profile.not_checked,
            do: source

      assert Enum.sort(risk.not_checked) == Enum.sort(unread)
      unclassified? = Enum.any?(risk.factors, fn {factor, _} -> factor in @review_factors end)
      assert risk.review_required == (unread != [] or unclassified?)
      assert is_nil(risk.score) == (unread != [])
      unassessed? = risk.level == :unassessed
      assert unassessed? == (unread != [])
      assert risk.score_floor >= 0.0 and risk.score_floor <= 1.0

      assert length(risk.factors) == length(@sources) - length(unread)
    end
  end

  # GitLab #2123: a record in a state outside the old vocabulary scored as no insolvency, and
  # an empty register answer as an active company.
  @tag :property
  property "read records are never scored as clean" do
    check all(profile <- profile()) do
      assert {:ok, risk} = RiskAssessment.calculate(profile)
      factors = Map.new(risk.factors)

      if :isir not in risk.not_checked and profile.isir != [] do
        refute Map.has_key?(factors, :no_insolvency)
      end

      if :commercial_register not in risk.not_checked and profile.commercial_register == [] do
        assert Map.has_key?(factors, :not_in_register)
        assert risk.review_required
      end
    end
  end
end
