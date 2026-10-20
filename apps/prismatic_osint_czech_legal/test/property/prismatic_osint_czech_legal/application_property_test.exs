defmodule PrismaticOsintCzechLegal.ApplicationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintCzechLegal.Application.

  The application is started by the test run, so its supervisor is registered. The old
  property used the underscored variables `_type`/`_args` and an unused alias; their warnings
  aborted `mix test --warnings-as-errors` after a green run (GitLab #2123), and its assertion
  `result != nil or is_nil(result)` could not fail.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  @tag :property
  property "start/2 answers with the running supervisor for any type and args" do
    supervisor = Process.whereis(PrismaticOsintCzechLegal.Supervisor)
    assert is_pid(supervisor)

    check all(
            type <- StreamData.member_of([:normal, :temporary, {:takeover, node()}]),
            args <- StreamData.list_of(StreamData.term(), max_length: 3)
          ) do
      assert {:error, {:already_started, ^supervisor}} =
               PrismaticOsintCzechLegal.Application.start(type, args)
    end
  end
end
