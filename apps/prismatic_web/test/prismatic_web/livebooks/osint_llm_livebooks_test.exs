defmodule PrismaticWeb.OsintLlmLivebooksTest do
  @moduledoc """
  Comprehensive test suite for Livebook files covering Extended OSINT & LLM features.

  Tests Livebook files for features F041-F060:
  - F041: OSINT Reports Dashboard
  - F042: Google Dorking Interface
  - F043: Dark Web Intelligence
  - F044: Social Intelligence
  - F045: Facebook Intelligence
  - F046: Financial Intelligence
  - F047: Link Analysis
  - F048: OSINT Graph Visualization
  - F049: OSINT Investigation Dashboard (Extended)
  - F050: Czech Legal OSINT
  - F051: EU OSINT Providers
  - F052: OSINT Analysis Tools
  - F053: Due Diligence Dashboard
  - F054: Browser Integration
  - F055: OSINT Search Platform
  - F056: LLM Hub
  - F057: Prompt Library
  - F058: Prompt IDE
  - F059: LLM IDE
  - F060: Transcript Viewer
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.LivebookTestHelper

  @livebook_base_path "livebooks/features"

  describe "F041: OSINT Reports Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f041_osint_reports.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.exists
      assert livebook.valid
    end

    test "contains report generation sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Report"))
    end
  end

  describe "F042: Google Dorking Interface Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f042_google_dorking.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains Google Dork examples" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &(String.contains?(&1, "Google") or String.contains?(&1, "Dork")))
    end
  end

  describe "F043: Dark Web Intelligence Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f043_dark_web.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains dark web monitoring sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Dark"))
    end
  end

  describe "F044: Social Intelligence Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f044_social_intelligence.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F045: Facebook Intelligence Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f045_facebook_intelligence.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F046: Financial Intelligence Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f046_financial_intelligence.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F047: Link Analysis Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f047_link_analysis.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains graph analysis sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Link"))
    end
  end

  describe "F048: OSINT Graph Visualization Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f048_osint_graph.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains graph visualization sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Graph"))
    end
  end

  describe "F049: OSINT Investigation Dashboard (Extended) Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f049_investigation_extended.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F050: Czech Legal OSINT Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f050_czech_legal_osint.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains Czech legal data sources" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &(String.contains?(&1, "Czech") or String.contains?(&1, "Legal")))
    end
  end

  describe "F051: EU OSINT Providers Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f051_eu_osint.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains EU data sources" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "EU"))
    end
  end

  describe "F052: OSINT Analysis Tools Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f052_analysis_tools.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains analysis tool examples" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &(String.contains?(&1, "Analysis") or String.contains?(&1, "Tool")))
    end
  end

  describe "F053: Due Diligence Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f053_due_diligence.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains due diligence workflow" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Diligence"))
    end
  end

  describe "F054: Browser Integration Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f054_browser_integration.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F055: OSINT Search Platform Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f055_search_platform.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains search platform features" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Search"))
    end
  end

  describe "F056: LLM Hub Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f056_llm_hub.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains LLM integration sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "LLM"))
    end
  end

  describe "F057: Prompt Library Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f057_prompt_library.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains prompt templates and examples" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Prompt"))
    end
  end

  describe "F058: Prompt IDE Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f058_prompt_ide.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains IDE features for prompt engineering" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &(String.contains?(&1, "IDE") or String.contains?(&1, "Prompt")))
    end
  end

  describe "F059: LLM IDE Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f059_llm_ide.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains LLM development environment features" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &(String.contains?(&1, "LLM") or String.contains?(&1, "IDE")))
    end
  end

  describe "F060: Transcript Viewer Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f060_transcript_viewer.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains conversation transcript features" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Transcript"))
    end
  end

  describe "Integration: OSINT Intelligence Workflow" do
    test "OSINT livebooks follow intelligence gathering workflow" do
      osint_livebooks = [
        "f041_osint_reports.livemd",
        "f042_google_dorking.livemd",
        "f047_link_analysis.livemd",
        "f048_osint_graph.livemd",
        "f052_analysis_tools.livemd"
      ]

      parsed_livebooks =
        osint_livebooks
        |> Enum.map(&Path.join(@livebook_base_path, &1))
        |> Enum.map(&LivebookTestHelper.parse_livebook/1)
        |> Enum.filter(& &1.exists)

      Enum.each(parsed_livebooks, fn livebook ->
        assert !Enum.empty?(livebook.code_cells)
        assert livebook.valid
      end)
    end
  end

  describe "Integration: LLM Development Workflow" do
    test "LLM livebooks follow development and testing workflow" do
      llm_livebooks = [
        "f056_llm_hub.livemd",
        "f057_prompt_library.livemd",
        "f058_prompt_ide.livemd",
        "f059_llm_ide.livemd",
        "f060_transcript_viewer.livemd"
      ]

      parsed_livebooks =
        llm_livebooks
        |> Enum.map(&Path.join(@livebook_base_path, &1))
        |> Enum.map(&LivebookTestHelper.parse_livebook/1)
        |> Enum.filter(& &1.exists)

      Enum.each(parsed_livebooks, fn livebook ->
        assert !Enum.empty?(livebook.code_cells)
        assert livebook.valid
      end)
    end
  end
end
