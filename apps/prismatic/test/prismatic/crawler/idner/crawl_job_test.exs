defmodule Prismatic.Crawler.Idner.CrawlJobTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Crawler.Idner.CrawlJob)
  end
end
