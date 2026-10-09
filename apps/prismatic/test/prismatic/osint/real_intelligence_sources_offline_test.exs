defmodule Prismatic.OSINT.RealIntelligenceSourcesOfflineTest do
  @moduledoc """
  Regression (GitLab #2093): the Czech business branch turned every failure of
  the public register or the insolvency register into `{:ok, %{}}` /
  `has_records: false`, so an unread ISIR produced
  `has_insolvency_record: false` — "no insolvency" one layer above a client
  that had just reported an error.

  No socket is opened (`Prismatic.Registries.OfflineCase`).
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.RealIntelligenceSources

  defp gather(ico), do: RealIntelligenceSources.gather_intelligence(ico, :ico, timeout: 20_000)

  test "sources that answer give a checked, negative insolvency result" do
    stub(&Fixtures.route/1)

    assert {:ok, intel} = gather("25725882")

    assert intel.sources_failed == []
    assert Enum.sort(intel.sources_queried) == [:ares, :justice_commercial, :justice_insolvency]
    assert intel.intelligence.legal.insolvency_checked
    assert intel.intelligence.legal.has_insolvency_record == false
    assert intel.intelligence.legal.commercial_register.basic_info.name == "REDACTED a.s."
    assert intel.intelligence.risk.complete
  end

  test "a debtor found by ISIR is a positive insolvency result" do
    stub(fn
      %Plug.Conn{host: "isir.justice.cz"} = conn ->
        Req.Test.html(conn, Fixtures.isir("lustrace_ic_25083325_one_debtor.html"))

      conn ->
        Fixtures.route(conn)
    end)

    assert {:ok, intel} = gather("25725882")
    assert intel.intelligence.legal.has_insolvency_record == true
  end

  test "an unread insolvency register is unknown, not \"no insolvency\"" do
    for respond <- [
          fn conn -> Plug.Conn.send_resp(conn, 500, "") end,
          fn conn -> Req.Test.html(conn, "<html><body>údržba</body></html>") end
        ] do
      stub(fn
        %Plug.Conn{host: "isir.justice.cz"} = conn -> respond.(conn)
        conn -> Fixtures.route(conn)
      end)

      assert {:ok, intel} = gather("25725882")

      assert intel.intelligence.legal.has_insolvency_record == nil
      refute intel.intelligence.legal.insolvency_checked
      assert [%{source: :justice_insolvency, reason: reason}] = intel.sources_failed
      assert is_binary(reason)
      refute :justice_insolvency in intel.sources_queried
      refute intel.intelligence.risk.complete

      assert "Not checked (source unavailable): justice_insolvency" in intel.intelligence.risk.factors
    end
  end

  test "an unread public register is reported as failed, not as an empty record" do
    stub(fn
      %Plug.Conn{host: "or.justice.cz"} = conn -> Plug.Conn.send_resp(conn, 503, "")
      conn -> Fixtures.route(conn)
    end)

    assert {:ok, intel} = gather("25725882")

    assert [%{source: :justice_commercial, reason: "{:http_error, 503}"}] = intel.sources_failed
    refute :justice_commercial in intel.sources_queried
    assert intel.intelligence.legal.commercial_register == %{}
    refute intel.intelligence.risk.complete
  end
end
