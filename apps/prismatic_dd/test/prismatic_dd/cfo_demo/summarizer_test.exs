defmodule PrismaticDd.CfoDemo.SummarizerTest do
  @moduledoc """
  TACH structural mirror — full behavior covered by
  `PrismaticDd.CfoDemoTest` (cfo_demo_test.exs) which exercises
  Summarizer.summarize/2, board_verdict/1, severity_for_verdict/1,
  what_is_unknown/1.
  """

  use ExUnit.Case, async: true

  test "module loads" do
    assert Code.ensure_loaded?(PrismaticDd.CfoDemo.Summarizer)
  end
end
