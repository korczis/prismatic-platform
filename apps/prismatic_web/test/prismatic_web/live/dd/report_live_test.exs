defmodule PrismaticWeb.DD.ReportLiveTest do
  @moduledoc """
  Tests for the NBS ReportLive LiveView module.

  Validates module structure, LiveView callback implementation,
  component imports, and Transformer integration.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.ReportLive

  describe "module structure" do
    test "module is compiled" do
      assert Code.ensure_loaded?(ReportLive)
    end

    test "implements mount/3" do
      exports = ReportLive.__info__(:functions)
      assert {:mount, 3} in exports
    end

    test "implements render/1" do
      exports = ReportLive.__info__(:functions)
      assert {:render, 1} in exports
    end

    test "is a LiveView module" do
      behaviours =
        ReportLive.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Phoenix.LiveView in behaviours
    end
  end

  describe "component dependencies" do
    test "Core components are importable" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.DD.NbsReport.Core)
    end

    test "Scoring components are importable" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.DD.NbsReport.Scoring)
    end

    test "Evidence components are importable" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.DD.NbsReport.Evidence)
    end

    test "Helpers module is importable" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.DD.NbsReport.Helpers)
    end

    test "Transformer is available" do
      assert Code.ensure_loaded?(PrismaticDd.Report.Transformer)
    end

    test "Facade module defines __using__ macro" do
      macros = PrismaticWeb.Components.DD.NbsReport.__info__(:macros)
      assert {:__using__, 1} in macros
    end
  end

  describe "Transformer integration contract" do
    test "Transformer returns all keys needed by render" do
      dc = %{
        id: "test-id",
        title: "Test",
        subject_name: "Test Corp",
        subject_type: "company",
        evidence_items: [],
        hypotheses: [],
        score_cards: [],
        recommendations: []
      }

      {:ok, assigns} = PrismaticDd.Report.Transformer.to_report_assigns(dc)

      # All keys used in render_report template
      required_keys = [
        :case_id,
        :report_title,
        :report_subtitle,
        :subject,
        :subject_type,
        :overall_score,
        :overall_pct,
        :confidence,
        :categories,
        :dimensions,
        :top_drivers,
        :hypotheses,
        :archetypes,
        :strengths,
        :weaknesses,
        :patterns,
        :missing_evidence,
        :stats,
        :verdict,
        :verdict_tagline
      ]

      for key <- required_keys do
        assert Map.has_key?(assigns, key), "Missing key: #{key}"
      end
    end
  end
end
