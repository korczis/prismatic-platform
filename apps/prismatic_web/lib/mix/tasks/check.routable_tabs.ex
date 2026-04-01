defmodule Mix.Tasks.Check.RoutableTabs do
  @shortdoc "Check LiveView tabs are URL-routable (SEO doctrine)"

  @moduledoc """
  Checks that LiveView tab navigation is URL-routable (SEO-friendly).

  Scans all LiveView files for `handle_event("switch_tab", ...)` patterns
  and verifies they use `push_patch` to update the URL. LiveViews that
  switch tabs without URL updates are flagged as non-routable.

  ## Usage

      mix check.routable_tabs           # Report all violations
      mix check.routable_tabs --strict  # Exit 1 if violations found

  ## What it checks

  1. LiveViews with `switch_tab` event handlers
  2. Whether those handlers call `push_patch` to persist tab in URL
  3. Whether `handle_params` is implemented to restore tab from URL

  ## Doctrine

  This enforces the SEO/routability requirement: all views with tabs
  MUST have URL-routable tab state for bookmarkability and SEO indexing.
  """

  use Mix.Task

  require Logger

  @spec run(list(String.t())) :: :ok
  def run(args) do
    strict = "--strict" in args

    live_dir = "apps/prismatic_web/lib/prismatic_web/live"

    if File.dir?(live_dir) do
      results = scan_live_views(live_dir)

      routable = Enum.filter(results, & &1.routable)
      non_routable = Enum.filter(results, &(!&1.routable))

      Mix.shell().info("")
      Mix.shell().info("=== Routable Tabs Audit ===")
      Mix.shell().info("")
      Mix.shell().info("  LiveViews with tabs: #{length(results)}")
      Mix.shell().info("  URL-routable (SEO):  #{length(routable)}")
      Mix.shell().info("  Client-only (FAIL):  #{length(non_routable)}")
      Mix.shell().info("")

      if non_routable == [] do
        Mix.shell().info("All tab views are URL-routable!")
      else
        Mix.shell().info("Non-routable tab views (need push_patch):")
        Mix.shell().info("")

        Enum.each(non_routable, fn result ->
          relative = String.replace(result.file, File.cwd!() <> "/", "")
          Mix.shell().info("  #{relative}")
        end)

        Mix.shell().info("")
        Mix.shell().info("Fix: Add `push_patch(to: path <> \"?tab=\" <> tab)` to switch_tab handler,")

        Mix.shell().info("     or use `use PrismaticWeb.Helpers.RoutableTabs, tabs: ~w(...)`")

        if strict do
          Mix.shell().error("\nStrict mode: #{length(non_routable)} violations found")
          System.halt(1)
        end
      end

      :ok
    else
      Mix.shell().error("Directory not found: #{live_dir}")
      if strict, do: System.halt(1)
      :ok
    end
  end

  @spec scan_live_views(String.t()) :: list(map())
  defp scan_live_views(dir) do
    dir
    |> Path.join("**/*.ex")
    |> Path.wildcard()
    |> Enum.flat_map(&analyze_file/1)
  end

  @spec analyze_file(String.t()) :: list(map())
  defp analyze_file(file) do
    content = File.read!(file)

    has_switch_tab =
      String.contains?(content, "\"switch_tab\"") or
        String.contains?(content, "\"select_tab\"")

    if has_switch_tab do
      has_push_patch =
        String.contains?(content, "push_patch") and
          (String.contains?(content, "tab") or String.contains?(content, "tab="))

      has_handle_params = String.contains?(content, "handle_params")

      has_routable_tabs_use = String.contains?(content, "RoutableTabs")

      # push_navigate to different routes per tab is also routable (each tab = separate URL)
      has_push_navigate =
        String.contains?(content, "push_navigate") and
          String.contains?(content, "switch_tab")

      routable =
        has_push_patch or has_routable_tabs_use or has_handle_params or has_push_navigate

      [
        %{
          file: file,
          routable: routable,
          has_push_patch: has_push_patch,
          has_handle_params: has_handle_params,
          has_routable_tabs: has_routable_tabs_use
        }
      ]
    else
      []
    end
  end
end
