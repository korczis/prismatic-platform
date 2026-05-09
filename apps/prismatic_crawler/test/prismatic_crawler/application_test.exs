defmodule PrismaticCrawler.ApplicationTest do
  @moduledoc """
  Smoke tests for PrismaticCrawler.Application.

  Application is opt-in auto-start gated — boots a minimal empty
  supervisor unless `START_PRISMATIC_CRAWLER=true` env var or
  `config :prismatic_crawler, :auto_start, true` is set.
  """

  use ExUnit.Case, async: true

  test "application module loads and exposes start/2 callback" do
    assert Code.ensure_loaded?(PrismaticCrawler.Application)
    assert function_exported?(PrismaticCrawler.Application, :start, 2)
  end

  test "application supervisor is reachable when started" do
    case Process.whereis(PrismaticCrawler.Supervisor) do
      nil -> :ok
      pid -> assert Process.alive?(pid)
    end
  end
end
