defmodule Prismatic.OSINT.MeilisearchSyncWorkerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.OSINT.MeilisearchSyncWorker)
  end
end
