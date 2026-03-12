defmodule PrismaticWeb.StatusBadgeRegressionTest do
  @moduledoc """
  Regression test for status_badge/1 consolidation.

  Root cause: status_badge/1 was defined in both TypographyComponents (auto-imported
  via html_helpers in PrismaticWeb) and Flowbite, causing ambiguous import errors
  when LiveViews explicitly imported Flowbite.

  Fix: Removed status_badge from TypographyComponents entirely. Single source of
  truth is now PrismaticWeb.Components.Flowbite.StatusBadge (richer API with label,
  pulse, semantic colors). This is a permanent NWB fix — no backwards compatibility.
  """
  use ExUnit.Case, async: true

  describe "status_badge consolidation" do
    test "status_badge removed from TypographyComponents" do
      refute function_exported?(PrismaticWeb.Components.TypographyComponents, :status_badge, 1),
             "status_badge must not exist in TypographyComponents (causes import conflicts)"
    end

    test "status_badge exists in Flowbite as single source of truth" do
      assert function_exported?(PrismaticWeb.Components.Flowbite, :status_badge, 1),
             "status_badge must exist in Flowbite components"
    end

    test "all affected LiveViews compile without import conflicts" do
      modules = [
        PrismaticWeb.Osint.InvestigationLive,
        PrismaticWeb.EmailInvestigationLive,
        PrismaticWeb.InvestigationPipelineLive
      ]

      for module <- modules do
        assert Code.ensure_loaded?(module),
               "#{inspect(module)} must compile without ambiguous import errors"
        assert function_exported?(module, :mount, 3)
      end
    end

    test "LiveView files use clean Flowbite import (no except clause needed)" do
      files = [
        "apps/prismatic_web/lib/prismatic_web/live/osint/investigation_live.ex",
        "apps/prismatic_web/lib/prismatic_web/live/email_investigation_live.ex",
        "apps/prismatic_web/lib/prismatic_web/live/investigation_pipeline_live.ex"
      ]

      for file <- files do
        content = File.read!(file)
        assert content =~ "import PrismaticWeb.Components.Flowbite",
               "#{file} should import Flowbite cleanly"
        refute content =~ "except: [status_badge: 1]",
               "#{file} should not need except clause (conflict resolved at source)"
      end
    end

    test "templates use standard unqualified status_badge calls" do
      templates = [
        "apps/prismatic_web/lib/prismatic_web/live/osint/investigation_live.html.heex",
        "apps/prismatic_web/lib/prismatic_web/live/email_investigation_live.html.heex",
        "apps/prismatic_web/lib/prismatic_web/live/investigation_pipeline_live.html.heex"
      ]

      for template <- templates do
        content = File.read!(template)
        assert content =~ "<.status_badge",
               "#{template} should use standard <.status_badge calls"
        refute content =~ "Flowbite.status_badge",
               "#{template} should not need qualified calls (conflict resolved at source)"
      end
    end
  end

  describe "NWB permanent architecture validation" do
    test "no duplicate status_badge definitions in globally-imported modules" do
      # html_helpers auto-imports these modules into every LiveView.
      # None of them should define status_badge/1 (only Flowbite should).
      globally_imported = [
        PrismaticWeb.Components.TypographyComponents,
        PrismaticWeb.Components.UIComponents,
        PrismaticWeb.Components.Navigation,
        PrismaticWeb.Components.PageHeader,
        PrismaticWeb.CoreComponents
      ]

      for module <- globally_imported do
        if Code.ensure_loaded?(module) do
          refute function_exported?(module, :status_badge, 1),
                 "#{inspect(module)} must not define status_badge/1 (conflicts with Flowbite)"
        end
      end
    end
  end
end
