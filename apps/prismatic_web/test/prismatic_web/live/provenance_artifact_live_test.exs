defmodule PrismaticWeb.ProvenanceArtifactLiveTest do
  @moduledoc """
  Tests for the ADR-028 evidence drill-down page. Covers the happy path
  (allowlisted source, integrity verification) and, importantly, the
  security boundary: an artifact from a source outside the public
  allowlist must be indistinguishable from a nonexistent hash, since
  `provenance_artifacts` is a shared, unscoped table written by other
  OSINT/DD subsystems.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticOsintCore.ProvenanceArtifacts

  setup do
    previous = Application.get_env(:prismatic_osint_core, :repo)
    Application.put_env(:prismatic_osint_core, :repo, Prismatic.Repo)
    on_exit(fn -> Application.put_env(:prismatic_osint_core, :repo, previous) end)
    :ok
  end

  defp create_artifact!(source_id, raw \\ %{"company_name" => "ACME s.r.o."}) do
    fingerprint = ProvenanceArtifacts.compute_request_fingerprint(source_id, "test-query", %{})

    {:ok, artifact} =
      ProvenanceArtifacts.create_from_raw(%{
        raw_data: raw,
        source_id: source_id,
        request_fingerprint: fingerprint
      })

    artifact
  end

  describe "unknown hash" do
    test "shows a not-found message, not an error", %{conn: conn} do
      fake_hash = String.duplicate("ab", 32)
      {:ok, _view, html} = live(conn, ~p"/investigate/artifact/#{fake_hash}")

      assert html =~ "No provenance artifact found"
    end
  end

  describe "allowlisted source" do
    test "renders the raw content and a valid integrity badge", %{conn: conn} do
      artifact = create_artifact!("czech-business-ares")

      {:ok, _view, html} = live(conn, ~p"/investigate/artifact/#{artifact.content_hash}")

      assert html =~ "czech-business-ares"
      assert html =~ "Integrity verified"
      assert html =~ artifact.content_hash
    end
  end

  describe "source outside the public allowlist" do
    test "is treated exactly like a not-found hash, not disclosed", %{conn: conn} do
      artifact = create_artifact!("some-other-internal-osint-tool")

      {:ok, _view, html} = live(conn, ~p"/investigate/artifact/#{artifact.content_hash}")

      assert html =~ "No provenance artifact found"
      refute html =~ "some-other-internal-osint-tool"
    end
  end
end
