defmodule Mix.Tasks.Quality.ForbiddenPatternsTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Quality.ForbiddenPatterns

  describe "whitelisted_path?/1 — doctrine-checker self-reference exemption" do
    test "nmnd.ex is whitelisted (its moduledoc documents the markers it detects)" do
      assert ForbiddenPatterns.whitelisted_path?(
               "apps/prismatic/lib/mix/tasks/check/doctrines/nmnd.ex"
             )
    end

    test "nmnd_test.exs is whitelisted (its fixtures deliberately contain the markers)" do
      assert ForbiddenPatterns.whitelisted_path?(
               "apps/prismatic/test/mix/tasks/check/doctrines/nmnd_test.exs"
             )
    end

    test "a sibling doctrine checker under the same path is whitelisted too" do
      assert ForbiddenPatterns.whitelisted_path?(
               "apps/prismatic/lib/mix/tasks/check/doctrines/perf.ex"
             )
    end

    test "an unrelated lib/ file under a similarly-named path is NOT whitelisted" do
      # Guards against a regex broad enough to swallow real production code
      # just because it shares "doctrines" in its path.
      refute ForbiddenPatterns.whitelisted_path?(
               "apps/prismatic_web/lib/prismatic_web/live/hub/doctrines_dashboard_live.ex"
             )
    end

    test "an ordinary lib/ file is not whitelisted" do
      refute ForbiddenPatterns.whitelisted_path?(
               "apps/prismatic/lib/prismatic/mycelium/commander.ex"
             )
    end
  end
end
