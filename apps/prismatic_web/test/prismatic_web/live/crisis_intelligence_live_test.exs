defmodule PrismaticWeb.CrisisIntelligenceLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.CrisisIntelligenceLive - crisis intelligence pipeline dashboard.

  Note: CrisisIntelligenceLive does not have a route in the router, so we test
  the module's structure and callback existence directly.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.CrisisIntelligenceLive

  describe "module structure" do
    test "exports mount/3 callback" do
      assert function_exported?(CrisisIntelligenceLive, :mount, 3)
    end

    test "exports render/1 callback" do
      assert function_exported?(CrisisIntelligenceLive, :render, 1)
    end

    test "exports handle_info/2 for refresh_dashboard" do
      assert function_exported?(CrisisIntelligenceLive, :handle_info, 2)
    end
  end

  # GitLab #2133: the Intelligence Stream tile rendered `active_sources || 0` and
  # ignored :source_catalogue, so an unread or still-empty catalogue read as a measured
  # "0 Active Sources".
  describe "intelligence_sources_label/1" do
    test "counts the sources of an available catalogue" do
      assert CrisisIntelligenceLive.intelligence_sources_label(%{
               source_catalogue: :available,
               active_sources: 3
             }) == "3 Active Sources"
    end

    test "names a catalogue that lists no tools yet instead of counting zero" do
      label =
        CrisisIntelligenceLive.intelligence_sources_label(%{
          source_catalogue: :empty,
          active_sources: 0
        })

      assert label == "No OSINT sources discovered yet"
      refute label =~ "0 Active Sources"
    end

    test "names an unreadable catalogue and why" do
      label =
        CrisisIntelligenceLive.intelligence_sources_label(%{
          source_catalogue: {:unavailable, :tool_registry_not_running},
          active_sources: 0
        })

      assert label ==
               "OSINT source catalogue unavailable: The OSINT tool registry is not running."
    end

    test "names a stream that did not answer" do
      for status <- [
            %{status: :error, message: "Intelligence stream unavailable"},
            %{active_sources: 0},
            :initializing
          ] do
        assert CrisisIntelligenceLive.intelligence_sources_label(status) ==
                 "Intelligence stream unavailable",
               inspect(status)
      end
    end
  end
end
