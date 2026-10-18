defmodule Prismatic.OSINT.CzechLegal.Agents.ISIRAgentTest do
  @moduledoc """
  Regression (GitLab #2094 item 1): `ISIRAgent` published the old client's
  `{:ok, []}` for an unread page as a clean result, counted every listed
  proceeding as active and summed absent claims as zero debt. The agent now
  passes the client's answer through and its summary reads only what the
  result list shows.

  Served with the ISIR pages captured on 2026-10-08
  (`test/fixtures/isir/README.md`). No socket is opened.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.CzechLegal.Agents.ISIRAgent

  doctest Prismatic.OSINT.CzechLegal.Agents.ISIRAgent

  defp serve(html) do
    test_pid = self()

    stub(fn conn ->
      send(test_pid, {:isir_query, conn.request_path, URI.decode_query(conn.query_string)})
      Req.Test.html(conn, html)
    end)
  end

  # Pages that are not a readable ISIR result list. The second has the shape
  # the old selectors looked for; the old client read it as a clean answer.
  defp corrupt_pages do
    one = Fixtures.isir("lustrace_ic_25083325_one_debtor.html")

    [
      "<html><body></body></html>",
      """
      <html><body><table class="isir-table"><tbody>
      <tr class="result"><td>INS 1/2024</td><td>Krajský soud</td><td>Někdo</td></tr>
      </tbody></table></body></html>
      """,
      "<html><body><h1>Služba je dočasně nedostupná</h1></body></html>",
      String.replace(one, "<b>1</b>", "<b>2</b>"),
      Fixtures.html("search_ico_00000019_zero_hits.html")
    ]
  end

  describe "ISIRAgent passes the client's answer through" do
    setup do
      if Process.whereis(ISIRAgent) == nil, do: start_supervised!({ISIRAgent, name: ISIRAgent})
      :ok
    end

    defp run(entity_id, entity_type \\ :company) do
      # The agent's GenServer makes the request, not the test process; the
      # allowance needs the stub registered first (serve/1 runs before this).
      Req.Test.allow(stub_name(), self(), Process.whereis(ISIRAgent))

      ISIRAgent.execute_task(%{
        investigation_id: nil,
        entity_id: entity_id,
        entity_type: entity_type
      })
    end

    test "a known debtor reaches the agent's result with its court" do
      serve(Fixtures.isir("lustrace_ic_25083325_one_debtor.html"))

      assert {:ok, %{source: :isir, data: data}} = run("25083325")
      assert data.stated_count == 1
      assert data.truncated == false

      assert [proceeding] = data.proceedings
      assert proceeding.debtor_name == "Sberbank CZ, a.s. v likvidaci"
      assert proceeding.court_name == "Městského soudu v Praze"
      assert proceeding.case_number == "MSPH 95 INS 12575 / 2022"
    end

    test "the zero-debtor page is an empty result, a corrupt page is an error" do
      serve(Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))

      assert {:ok, %{data: %{proceedings: [], stated_count: 0, truncated: false}}} =
               run("25725882")

      for html <- corrupt_pages() do
        serve(html)
        assert {:error, {:parse_error, _why}} = run("25083325")
      end
    end

    test "a truncated list is flagged in the agent's result" do
      serve(Fixtures.isir_page(60, 50))

      assert {:ok, %{data: %{truncated: true, stated_count: 60, proceedings: proceedings} = data}} =
               run("25083325")

      assert length(proceedings) == 50
      # The 10 debtors ISIR left out may be active: count and debt are unknown,
      # the visible part is a lower bound.
      assert data.active_count == nil
      assert data.total_debt == nil
      assert is_integer(data.active_count_at_least)
    end

    test "an individual is searched by first name and surname" do
      serve(Fixtures.isir_person_page("Martin Pavlík", "01.02.1980", "Brno, Kotlářská 12"))

      assert {:ok, %{data: %{proceedings: [%{debtor_name: "Martin Pavlík"}]}}} =
               run("Martin Pavlík", :individual)

      assert_received {:isir_query, _path,
                       %{"nazev_osoby" => "Pavlík", "jmeno_osoby" => "Martin"}}
    end
  end

  # Review finding P1-1 (#2094): the agent counted every proceeding without an
  # end date as active (the list never has one, so closed cases counted too)
  # and summed absent claims as zero debt.
  describe "the agent's summary reads only what the result list shows" do
    setup do
      if Process.whereis(ISIRAgent) == nil, do: start_supervised!({ISIRAgent, name: ISIRAgent})
      :ok
    end

    defp summary(html) do
      serve(html)
      Req.Test.allow(stub_name(), self(), Process.whereis(ISIRAgent))

      assert {:ok, %{data: data}} =
               ISIRAgent.execute_task(%{
                 investigation_id: nil,
                 entity_id: "25083325",
                 entity_type: :company
               })

      data
    end

    test "the captured Sberbank case (declared bankruptcy) is one active proceeding" do
      data = summary(Fixtures.isir("lustrace_ic_25083325_one_debtor.html"))

      assert [%{state: :active, status: "Prohlášený konkurs"} = proceeding] = data.proceedings
      assert data.active_count == 1
      assert data.unknown_state_count == 0
      # The list carries no claims: the debt is unknown, not zero.
      assert data.total_debt == nil
      assert proceeding.total_claims == nil
      assert proceeding.proceeding_type == nil
      assert proceeding.administrator_name == nil
    end

    test "a case the register marks closed is not counted as active" do
      data = summary(Fixtures.isir_case_page("Odškrtnutá - skončená věc", closed: true))

      assert [%{state: :closed}] = data.proceedings
      assert data.active_count == 0
      assert data.total_debt == nil
    end

    test "a case marked current whose wording says it ended makes the count unknown" do
      data = summary(Fixtures.isir_case_page("Pravomocně skončená věc"))

      assert [%{state: :unknown}] = data.proceedings
      assert data.active_count == nil
      assert data.unknown_state_count == 1
    end

    test "other ending wordings on a case marked current also make the count unknown" do
      for wording <- ["Řízení zastaveno", "Insolvenční návrh odmítnut", "Zpětvzetí návrhu"] do
        data = summary(Fixtures.isir_case_page(wording))
        assert [%{state: :unknown}] = data.proceedings, wording
        assert data.active_count == nil
      end
    end

    test "no proceedings is zero active and zero debt" do
      data = summary(Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))

      assert data.active_count == 0
      assert data.unknown_state_count == 0
      assert Decimal.equal?(data.total_debt, 0)
    end
  end
end
