defmodule Prismatic.Investigations.OsintEnrichment.JusticeIsirCoverageTest do
  @moduledoc """
  Regression (GitLab #2094 item 6): `Justice.search_isir/2` used the bare-list
  `JusticeClient.search_insolvency/1`, so when ISIR found more than the 50
  debtors one request returns, the entities were built from the first 50 and
  nothing in the result said so. `search_metadata` now carries ISIR's
  `stated_count` and `truncated`, and `max_results_applied` when the caller's
  own `:max_results` dropped some.

  ISIR is served from the captured one-debtor page (`Prismatic.OrJusticeFixtures`);
  the pipeline writes to the sandboxed test database. No socket is opened.
  """
  use Prismatic.DataCase, async: false

  import Prismatic.Registries.OfflineCase, only: [stub: 1]

  alias Prismatic.Investigations
  alias Prismatic.Investigations.OsintEnrichment.Justice
  alias Prismatic.OrJusticeFixtures, as: Fixtures

  setup {Prismatic.Registries.OfflineCase, :route_requests_to_stub}

  setup do
    {:ok, case_record} =
      Investigations.create_case(%{
        identifier: "25083325",
        identifier_type: :ico,
        priority: :normal,
        tags: ["osint", "isir_coverage_test"]
      })

    %{case_id: case_record.id}
  end

  @opts [include_details: false, skip_indexing: true, skip_raw_storage: true]

  defp search(case_id, opts) do
    Justice.search_isir(%{query: "25083325", type: :ico, case_id: case_id}, opts)
  end

  test "a list ISIR cut off is flagged in search_metadata", %{case_id: case_id} do
    stub(fn conn -> Req.Test.html(conn, Fixtures.isir_page(60, 50)) end)

    assert {:ok, %{search_metadata: metadata}} = search(case_id, [{:max_results, 50} | @opts])

    assert metadata.truncated == true
    assert metadata.stated_count == 60
    assert metadata.max_results_applied == false
  end

  test "a complete list is not flagged; max_results cutting it is", %{case_id: case_id} do
    stub(fn conn -> Req.Test.html(conn, Fixtures.isir_page(3, 3)) end)

    assert {:ok, %{search_metadata: complete}} = search(case_id, @opts)
    assert %{truncated: false, stated_count: 3, max_results_applied: false} = complete

    assert {:ok, %{search_metadata: limited}} = search(case_id, [{:max_results, 2} | @opts])
    assert %{truncated: false, stated_count: 3, max_results_applied: true} = limited
  end

  # Review finding P2-4 (#2094): the failure branch returned the bare
  # {category, reason}; integration_result() states {:error, {category, reason}}.
  test "every failure is {:error, {category, reason}}", %{case_id: case_id} do
    stub(fn conn -> Plug.Conn.send_resp(conn, 503, "") end)

    assert {:error, {:justice_client, {:api_error, 503}}} = search(case_id, @opts)

    assert {:error, {:validation, :case_id_missing}} =
             Justice.search_isir(%{query: "25083325", type: :ico}, @opts)

    assert {:error, {:validation, :invalid_type}} =
             Justice.search_isir(%{query: "25083325", type: :vat, case_id: case_id}, @opts)
  end

  # Adversarial review of #2115: every detail fetch now waits for an ISIR slot
  # first, so it runs out of time more often, and a timed-out fetch removed
  # the entry ISIR had found. With every fetch timed out the search answered
  # {:error, {:no_results, _}}, the same as "no debtor".
  test "an entry whose detail fetch times out is kept, not dropped", %{case_id: case_id} do
    test_pid = self()

    stub(fn conn ->
      case conn.request_path do
        "/isir/ueu/evidence_upadcu_detail.do" ->
          send(test_pid, :detail_requested)
          # Never answers; the fetch task is killed at :timeout.
          receive do
            :never_sent -> conn
          end

        _search ->
          Req.Test.html(conn, Fixtures.isir_page(2, 2))
      end
    end)

    opts = [include_details: true, timeout: 200, skip_indexing: true, skip_raw_storage: true]

    assert {:ok, %{entities: entities, search_metadata: metadata}} = search(case_id, opts)
    assert_received :detail_requested
    assert length(entities) == 2
    assert %{stated_count: 2, truncated: false} = metadata
  end

  test "an unreadable ISIR page is an error, not an empty result", %{case_id: case_id} do
    stub(fn conn -> Req.Test.html(conn, "<html><body>údržba</body></html>") end)

    assert {:error, {:justice_client, {:unexpected_page, :no_result_count}}} =
             search(case_id, @opts)
  end
end
