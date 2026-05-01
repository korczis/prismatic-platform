defmodule PrismaticDd.CfoDemo.ExporterTest do
  @moduledoc """
  TACH structural mirror — full behavior covered by
  `PrismaticDd.CfoDemoTest` (cfo_demo_test.exs) which exercises
  Exporter.to_html/1, to_markdown/1, export/2 directly.
  """

  use ExUnit.Case, async: true

  test "module loads" do
    assert Code.ensure_loaded?(PrismaticDd.CfoDemo.Exporter)
  end
end
