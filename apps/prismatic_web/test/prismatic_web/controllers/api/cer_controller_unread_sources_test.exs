defmodule PrismaticWeb.API.CerControllerUnreadSourcesTest do
  @moduledoc """
  Regression tests for GitLab #2120: the CER API answered vetting and screening results with
  `compliant` and `sources_checked` only. `review_required` and `sources_not_checked` were
  dropped, so a client could not tell a clean result from one whose sources were not read.

  The results are primed in the CER cache that `GET /api/cer/vettings/:id` and
  `GET /api/cer/screenings/:id` read first, so no source is queried.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.ConnTest

  alias PrismaticCer.Cache
  alias PrismaticWeb.API.CerController

  @api_key "test-api-key-123"

  # The CER API authenticates against the configured keys; nothing configures one for the
  # test environment, so this test registers its own and restores the previous setting.
  setup %{conn: conn} do
    original_keys = Application.get_env(:prismatic_cer, :api_keys, [])
    original_skip = Application.get_env(:prismatic_cer, :skip_api_auth, false)

    Application.put_env(:prismatic_cer, :api_keys, [
      %{key: @api_key, name: "CER unread sources test", client_id: "test-client", scopes: [:read]}
    ])

    Application.put_env(:prismatic_cer, :skip_api_auth, false)

    on_exit(fn ->
      Application.put_env(:prismatic_cer, :api_keys, original_keys)
      Application.put_env(:prismatic_cer, :skip_api_auth, original_skip)
    end)

    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-api-key", @api_key)

    {:ok, conn: conn}
  end

  defp vetting(overrides) do
    Map.merge(
      %{
        id: "VET-20261020-#{System.unique_integer([:positive])}",
        ico: "12345678",
        company_name: "Test s.r.o.",
        risk_score: 0.1,
        risk_level: :minimal,
        compliant: false,
        review_required: true,
        sources_checked: [:ares, :commercial_register],
        sources_not_checked: [:isir, :court_cases],
        metadata: %{},
        vetted_at: ~U[2026-10-20 00:00:00Z]
      },
      overrides
    )
  end

  defp screening(overrides) do
    Map.merge(
      %{
        id: "SCR-2120-#{System.unique_integer([:positive])}",
        name: "Jan Novák",
        risk_score: 0.1,
        risk_level: :minimal,
        compliant: false,
        review_required: true,
        findings: [],
        sources_checked: [:ares],
        sources_not_checked: [:isir],
        metadata: %{},
        screened_at: ~U[2026-10-20 00:00:00Z]
      },
      overrides
    )
  end

  describe "GET /api/cer/vettings/:id" do
    test "answers review_required and sources_not_checked", %{conn: conn} do
      result = vetting(%{})
      :ok = Cache.put(:cer_vetting, "id:#{result.id}", result)
      on_exit(fn -> Cache.delete(:cer_vetting, "id:#{result.id}") end)

      body = conn |> get(~p"/api/cer/vettings/#{result.id}") |> json_response(200)

      assert body["compliant"] == false
      assert body["review_required"] == true
      assert body["sources_not_checked"] == ["isir", "court_cases"]
    end

    test "positive control: a clean vetting answers an empty sources_not_checked", %{conn: conn} do
      result = vetting(%{compliant: true, review_required: false, sources_not_checked: []})
      :ok = Cache.put(:cer_vetting, "id:#{result.id}", result)
      on_exit(fn -> Cache.delete(:cer_vetting, "id:#{result.id}") end)

      body = conn |> get(~p"/api/cer/vettings/#{result.id}") |> json_response(200)

      assert body["review_required"] == false
      assert body["sources_not_checked"] == []
    end
  end

  describe "GET /api/cer/screenings/:id" do
    test "answers review_required and sources_not_checked", %{conn: conn} do
      result = screening(%{})
      :ok = Cache.put(:cer_screening, "id:#{result.id}", result)
      on_exit(fn -> Cache.delete(:cer_screening, "id:#{result.id}") end)

      body = conn |> get(~p"/api/cer/screenings/#{result.id}") |> json_response(200)

      assert body["review_required"] == true
      assert body["sources_not_checked"] == ["isir"]
    end
  end

  # A result read back from the database carries `sources_not_checked` only in its metadata,
  # with string keys, and no `review_required`.
  describe "format_vetting_result/1 for a result read from the database" do
    test "sources_not_checked comes from the metadata, and an unread source is review required" do
      result =
        vetting(%{sources_not_checked: nil, metadata: %{"sources_not_checked" => ["isir"]}})
        |> Map.delete(:review_required)

      body = CerController.format_vetting_result(result)

      assert body.sources_not_checked == ["isir"]
      assert body.review_required == true
    end

    test "a result that records neither is review_required null, never false" do
      result =
        vetting(%{sources_not_checked: nil, metadata: %{}})
        |> Map.delete(:review_required)

      body = CerController.format_vetting_result(result)

      assert body.sources_not_checked == []
      assert body.review_required == nil
    end

    test "a malformed stored source is rendered, not a crash" do
      result =
        vetting(%{sources_not_checked: nil, metadata: %{"sources_not_checked" => [{:isir, :timeout}]}})
        |> Map.delete(:review_required)

      assert CerController.format_vetting_result(result).sources_not_checked == ["{:isir, :timeout}"]
    end
  end
end
