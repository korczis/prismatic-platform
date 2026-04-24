defmodule PrismaticCore.Ingest.DlqTest do
  @moduledoc """
  Unit tests for the Dlq module's decidable surface — the bits that
  don't need a live Postgres. Real move/replay/abandon atomicity is
  covered by integration tests in `apps/prismatic/test/` under a
  DataCase sandbox.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Ingest.Dlq
  alias PrismaticCore.Ingest.Outbox.Row

  describe "max_retries/1 — configuration + defaults" do
    test "defaults to 20 (Oban convention) when no opts or app env" do
      # Scoped clear of any test-env override.
      prior = Application.get_env(:prismatic_core, Dlq, [])
      Application.delete_env(:prismatic_core, Dlq)

      try do
        assert Dlq.max_retries() == 20
      after
        Application.put_env(:prismatic_core, Dlq, prior)
      end
    end

    test "opts override takes precedence" do
      assert Dlq.max_retries(max_retries: 5) == 5
    end

    test "application env provides a default when opts are silent" do
      Application.put_env(:prismatic_core, Dlq, max_retries: 3)

      try do
        assert Dlq.max_retries() == 3
      after
        Application.delete_env(:prismatic_core, Dlq)
      end
    end

    test "opts win over app env" do
      Application.put_env(:prismatic_core, Dlq, max_retries: 99)

      try do
        assert Dlq.max_retries(max_retries: 2) == 2
      after
        Application.delete_env(:prismatic_core, Dlq)
      end
    end
  end

  describe "exhausted?/2 — retry-count boundary" do
    test "returns false while retry_count + 1 <= max_retries" do
      refute Dlq.exhausted?(%Row{retry_count: 0}, max_retries: 3)
      refute Dlq.exhausted?(%Row{retry_count: 1}, max_retries: 3)
      refute Dlq.exhausted?(%Row{retry_count: 2}, max_retries: 3)
    end

    test "returns true when the NEXT retry would push past max_retries" do
      assert Dlq.exhausted?(%Row{retry_count: 3}, max_retries: 3)
      assert Dlq.exhausted?(%Row{retry_count: 100}, max_retries: 3)
    end

    test "uses default max_retries when opts not provided" do
      # prior test cleanup may have left the env dirty; this test is robust
      # either way because 19 < 20 (default) and 20 == 20 (edge).
      refute Dlq.exhausted?(%Row{retry_count: 19})
      assert Dlq.exhausted?(%Row{retry_count: 20})
    end
  end
end
