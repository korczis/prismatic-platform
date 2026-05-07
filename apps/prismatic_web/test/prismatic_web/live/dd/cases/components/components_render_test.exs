defmodule PrismaticWeb.DD.Cases.ComponentsRenderTest do
  @moduledoc """
  Smoke render tests for the Phase 3 function components. Each test
  renders the component once with realistic assigns and asserts on
  observable HTML markers — no socket, no LiveViewTest mount.

  Locks down the rendering contract so the per-tab extraction can be
  refactored further without silently breaking the visible UI.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.CaseTimeline
  alias PrismaticWeb.DD.Cases.Components.GraphTab
  alias PrismaticWeb.DD.Cases.Components.InvestigationsTab
  alias PrismaticWeb.DD.Cases.Components.MarkdownTab
  alias PrismaticWeb.DD.Cases.Components.StatusWorkflowBar
  alias PrismaticWeb.DD.Cases.Components.TabHeader

  describe "CaseTimeline.case_timeline/1" do
    test "renders empty state when no entries" do
      html = render_component(&CaseTimeline.case_timeline/1, entries: [])
      assert html =~ "No timeline events"
    end

    test "renders entries with type-specific dots" do
      entries = [
        %{
          type: :created,
          label: "Case created",
          description: "first",
          timestamp: "2026-01-01 00:00"
        },
        %{
          type: :note,
          label: "Note added",
          description: "second",
          timestamp: "2026-01-02 00:00"
        }
      ]

      html = render_component(&CaseTimeline.case_timeline/1, entries: entries)
      assert html =~ "Case created"
      assert html =~ "Note added"
      assert html =~ "first"
      assert html =~ "second"
    end
  end

  describe "GraphTab.graph_tab/1" do
    test "empty state when no relationships" do
      html = render_component(&GraphTab.graph_tab/1, graph: [], entities: [])
      assert html =~ "No relationships mapped"
    end

    test "renders graph hook + layout buttons + relationship list when graph present" do
      entities = [%{id: "e1", name: "Alice", type: :person, identifiers: %{}}]
      graph = [%{id: "r1", from_id: "e1", to_id: "e1", type: :related_to, attributes: %{}}]

      html = render_component(&GraphTab.graph_tab/1, graph: graph, entities: entities)
      assert html =~ ~s(phx-hook="DDEntityGraph")
      assert html =~ "Force"
      assert html =~ "Hierarchy"
      assert html =~ "Cola"
      assert html =~ "Circle"
      assert html =~ "Alice"
    end
  end

  describe "InvestigationsTab.investigations_tab/1" do
    test "empty state with Run Investigation CTA" do
      html =
        render_component(&InvestigationsTab.investigations_tab/1,
          investigations: [],
          case_id: "case-123"
        )

      assert html =~ "No investigations yet"
      assert html =~ "Run Investigation"
      assert html =~ "/hub/dd/cases/case-123/investigate"
    end

    test "renders investigation cards with stats and findings" do
      inv = %{
        status: "completed",
        target_display_name: "John Doe",
        target_type: "person",
        completed_at: ~U[2026-01-01 12:00:00Z],
        inserted_at: ~U[2026-01-01 11:00:00Z],
        total_findings: 5,
        sources_queried: 10,
        successful_sources: ["a", "b", "c"],
        duration_ms: 12_000,
        findings: [
          %{risk_level: "high", title: "Suspicious LinkedIn", snippet: "found x", category: "social"}
        ]
      }

      html =
        render_component(&InvestigationsTab.investigations_tab/1,
          investigations: [inv],
          case_id: "c1"
        )

      assert html =~ "John Doe"
      assert html =~ "(person)"
      assert html =~ "completed"
      assert html =~ "5"
      assert html =~ "Suspicious LinkedIn"
      assert html =~ "high"
    end
  end

  describe "MarkdownTab.markdown_tab/1" do
    test "empty content shows 'No content yet'" do
      html =
        render_component(&MarkdownTab.markdown_tab/1,
          content: "",
          title: "README.md",
          tab: "readme"
        )

      assert html =~ "No content yet"
      assert html =~ "README.md"
    end

    test "renders markdown content as HTML inside the prose container" do
      html =
        render_component(&MarkdownTab.markdown_tab/1,
          content: "# Hello\n\nSome paragraph.",
          title: "AGENTS.md",
          tab: "agents"
        )

      assert html =~ "AGENTS.md"
      assert html =~ ~s(phx-hook="DDMarkdownContent")
      assert html =~ "Hello"
      assert html =~ "Some paragraph"
      assert html =~ "words"
    end
  end

  describe "StatusWorkflowBar.status_workflow_bar/1" do
    test "renders 4 workflow steps (draft/active/review/closed)" do
      html = render_component(&StatusWorkflowBar.status_workflow_bar/1, status: :draft)

      assert html =~ "Case Workflow"
      assert html =~ "Draft"
      assert html =~ "Active"
      assert html =~ "Review"
      assert html =~ "Closed"
    end

    test "shows Advance to Active when status is :draft" do
      html = render_component(&StatusWorkflowBar.status_workflow_bar/1, status: :draft)
      assert html =~ ~s(phx-click="advance_status")
      assert html =~ "Advance to"
    end

    test "no Advance button when status is :closed" do
      html = render_component(&StatusWorkflowBar.status_workflow_bar/1, status: :closed)
      refute html =~ ~s(phx-click="advance_status")
    end
  end

  describe "TabHeader.section_header/1 + tab_summary/2" do
    setup do
      case_data = %{name: "Acme", status: :active, risk_level: :medium}
      %{case_data: case_data}
    end

    test "section_header renders summary line + 3 export buttons", %{case_data: case_data} do
      html =
        render_component(&TabHeader.section_header/1,
          tab: :overview,
          case_data: case_data,
          case_entities: [],
          case_graph: []
        )

      assert html =~ "Acme"
      assert html =~ "0 entities"
      assert html =~ "JSON"
      assert html =~ "CSV"
      assert html =~ "Markdown"
      assert html =~ ~s(phx-click="export_tab")
    end

    test "tab_summary covers all 6 known tabs", %{case_data: case_data} do
      base = %{
        case_data: case_data,
        case_entities: [%{type: :person}, %{type: :company}],
        case_graph: [%{type: :related_to}],
        readme: "Hello world",
        agents_md: "agent prose",
        timeline_entries: [%{}, %{}]
      }

      assert TabHeader.tab_summary(:overview, base) =~ "Acme"
      assert TabHeader.tab_summary(:entities, base) =~ "2 entities"
      assert TabHeader.tab_summary(:graph, base) =~ "1 relationships"
      assert TabHeader.tab_summary(:readme, base) =~ "README.md"
      assert TabHeader.tab_summary(:agents, base) =~ "AGENTS.md"
      assert TabHeader.tab_summary(:timeline, base) =~ "Timeline"
    end

    test "tab_summary :entities returns 'No entities' when empty", %{case_data: case_data} do
      out =
        TabHeader.tab_summary(:entities, %{
          case_entities: [],
          case_data: case_data,
          case_graph: []
        })

      assert out =~ "No entities"
    end

    test "tab_summary :graph returns 'No relationships' when empty", %{case_data: case_data} do
      out =
        TabHeader.tab_summary(:graph, %{
          case_entities: [],
          case_data: case_data,
          case_graph: []
        })

      assert out =~ "No relationships"
    end
  end
end
