defmodule Credo.Check.Prismatic.LiveViewComponentPatternsTest do
  use Credo.Test.Case

  alias Credo.Check.Prismatic.LiveViewComponentPatterns

  @moduletag :prismatic_checks

  describe "inline style detection" do
    test "reports issue for inline style attribute" do
      source = ~s'''
      defmodule MyAppWeb.DashboardLive do
        use Phoenix.LiveView

        def render(assigns) do
          ~H"""
          <div style="color: red; padding: 10px;">
            Content
          </div>
          """
        end
      end
      '''

      issues = execute_check(source, LiveViewComponentPatterns)
      assert length(issues) >= 1
      assert Enum.any?(issues, &(&1.message =~ "TailwindCSS"))
    end

    test "accepts TailwindCSS classes" do
      source = ~s'''
      defmodule MyAppWeb.DashboardLive do
        use Phoenix.LiveView

        def render(assigns) do
          ~H"""
          <div class="text-red-500 p-2.5">
            Content
          </div>
          """
        end
      end
      '''

      issues = execute_check(source, LiveViewComponentPatterns)
      # Should only have PubSub-related issues if any
      style_issues = Enum.filter(issues, &(&1.message =~ "style"))
      assert style_issues == []
    end

    test "ignores non-LiveView modules" do
      source = """
      defmodule MyApp.Utils do
        def format_style(color) do
          "style=\\"color: \#{color}\\""
        end
      end
      """

      issues = execute_check(source, LiveViewComponentPatterns, [], "lib/utils.ex")
      assert issues == []
    end
  end

  describe "PubSub subscription patterns" do
    test "reports issue for PubSub without connected check" do
      source = """
      defmodule MyAppWeb.DashboardLive do
        use Phoenix.LiveView

        def mount(_params, _session, socket) do
          Phoenix.PubSub.subscribe(MyApp.PubSub, "updates")
          {:ok, socket}
        end
      end
      """

      issues = execute_check(source, LiveViewComponentPatterns)
      assert length(issues) >= 1
      assert Enum.any?(issues, &(&1.message =~ "connected?"))
    end

    test "accepts PubSub with connected check" do
      source = """
      defmodule MyAppWeb.DashboardLive do
        use Phoenix.LiveView

        def mount(_params, _session, socket) do
          if connected?(socket) do
            Phoenix.PubSub.subscribe(MyApp.PubSub, "updates")
          end
          {:ok, socket}
        end
      end
      """

      issues = execute_check(source, LiveViewComponentPatterns)
      pubsub_issues = Enum.filter(issues, &(&1.message =~ "PubSub"))
      assert pubsub_issues == []
    end

    test "ignores test LiveView modules" do
      source = """
      defmodule MyAppWeb.DashboardLiveTest do
        use ExUnit.Case

        def mount(_params, _session, socket) do
          Phoenix.PubSub.subscribe(MyApp.PubSub, "test")
          {:ok, socket}
        end
      end
      """

      issues =
        execute_check(source, LiveViewComponentPatterns, [], "test/live/dashboard_live_test.exs")

      assert issues == []
    end
  end

  defp execute_check(
         source,
         check,
         params \\ [],
         filename \\ "lib/my_app_web/live/dashboard_live.ex"
       ) do
    source
    |> to_source_file(filename)
    |> check.run(params)
  end
end
