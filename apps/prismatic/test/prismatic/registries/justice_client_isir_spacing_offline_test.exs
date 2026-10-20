defmodule Prismatic.Registries.JusticeClientIsirSpacingOfflineTest do
  @moduledoc """
  Regression (GitLab #2115, item 3): ISIR requests sent through
  `Prismatic.Registries.JusticeClient` (the due diligence pipeline,
  `CzechRegistryClient`, `PersonInvestigation`, ...) did not pass through
  `Prismatic.OSINT.CzechLegal.Clients.RateLimiter`, so concurrent callers sent
  them together and `Clients.ISIR`'s own spacing covered only its own
  requests. Req's retries went out unspaced as well.

  Every ISIR request of JusticeClient, each retry included, now waits for a
  slot of one source, `{JusticeClient, :isir}`, and `Clients.ISIR` takes its
  slots there too.

  The limiter is injected through JusticeClient's `:isir_reserve` setting. The
  injected function asks the real limiter for the slot, on a source of the
  test's own so that it never delays another test's ISIR requests, reports
  the call and the wait to the test, and hands JusticeClient a wait of zero:
  the spacing is read off the limiter's answers, nothing here sleeps for it.
  The `Req.Test` stub and the injected function both run in the calling
  process, so the order of their messages is the order of the calls.

  `Prismatic.Registries.OfflineCase` restores JusticeClient's configuration
  and the request options after each test. One test stops the limiter, so the
  module runs synchronously.
  """
  use Prismatic.Registries.OfflineCase, async: false

  # Failed ISIR requests and refused retries are logged as errors and warnings.
  @moduletag :capture_log

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.CzechLegal.Clients.ISIR
  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
  alias Prismatic.Registries.JusticeClient

  @osint_supervisor Prismatic.Supervisors.OSINTSupervisor
  @isir_source {JusticeClient, :isir}
  @zero_debtors "lustrace_ic_25725882_zero_debtors.html"
  # reserve/2 only computes waits, so the interval can be long: the bounds
  # below leave half of it for a slow machine between two calls.
  @interval 10_000

  setup do
    # OSINTSupervisor runs the limiter in the application tree; outside it the
    # test starts its own.
    Process.whereis(RateLimiter) || start_supervised!(RateLimiter)
    %{test_source: {__MODULE__, make_ref()}}
  end

  describe "ISIR requests through JusticeClient" do
    test "two back-to-back searches get slots one interval apart", %{test_source: test_source} do
      inject_limiter(test_source)
      stub(answer_with([:page]))

      assert {:ok, %{entries: []}} = JusticeClient.search_insolvency_page("25725882")
      assert {:ok, %{entries: []}} = JusticeClient.search_insolvency_page("25725882")

      assert [
               {:slot, @isir_source, @interval, {:ok, 0}},
               {:request, "isir.justice.cz", 200},
               {:slot, @isir_source, @interval, {:ok, second_wait}},
               {:request, "isir.justice.cz", 200}
             ] = events()

      # One interval after the first slot, less the time between the calls.
      assert second_wait <= @interval
      assert second_wait > div(@interval, 2)
    end

    test "the request waits for its slot" do
      test_pid = self()
      wait_ms = 150

      put_justice_config(
        isir_reserve: fn _source, _interval_ms ->
          send(test_pid, {:isir_event, :slot})
          {:ok, wait_ms}
        end
      )

      stub(fn conn ->
        send(test_pid, {:isir_event, {:request_at, System.monotonic_time(:millisecond)}})
        Req.Test.html(conn, Fixtures.isir(@zero_debtors))
      end)

      started = System.monotonic_time(:millisecond)
      assert {:ok, %{entries: []}} = JusticeClient.search_insolvency_page("25725882")

      assert [:slot, {:request_at, sent_at}] = events()
      assert sent_at - started >= wait_ms
    end

    test "a refused slot sends nothing" do
      test_pid = self()

      put_justice_config(
        isir_reserve: fn _source, _interval_ms ->
          send(test_pid, {:isir_event, :slot})
          {:error, {:rate_limiter_unavailable, :timeout}}
        end
      )

      stub(answer_with([:page]))

      assert {:error, {:rate_limiter_unavailable, :timeout}} =
               JusticeClient.search_insolvency_page("25725882")

      assert {:error, {:rate_limiter_unavailable, :timeout}} =
               JusticeClient.get_insolvency_details("INS 1/2026")

      assert events() == [:slot, :slot]
    end

    test "without the limiter process nothing is sent" do
      stop_rate_limiter()
      refute Process.whereis(RateLimiter)
      stub(answer_with([:page]))

      assert {:error, :rate_limiter_not_started} =
               JusticeClient.search_insolvency_page("25725882")

      assert {:error, :rate_limiter_not_started} =
               JusticeClient.search_person_insolvency_page({"Martin", "Pavlík"})

      # Clients.ISIR states the same answer for its own entry points.
      assert {:error, :rate_limiter_not_started} = ISIR.search_by_ico("25725882")
      assert {:error, :rate_limiter_not_started} = ISIR.search_by_name("Example s.r.o.")
      assert {:error, :rate_limiter_not_started} = ISIR.search_by_person_name("Martin Pavlík")

      assert {:error, :rate_limiter_not_started} =
               ISIR.get_proceeding_details("KSPH 45 INS 12345/2023")

      assert events() == []
    end
  end

  describe "a transient ISIR failure" do
    setup do
      # OfflineCase turns retries off (retry: false); these tests need them.
      Application.put_env(:prismatic, :registries_req_options, plug: {Req.Test, stub_name()})
      :ok
    end

    test "is retried in a slot of its own", %{test_source: test_source} do
      inject_limiter(test_source)
      stub(answer_with([503, :page]))

      handler = "issue-2115-isir-attempts-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler,
          [:prismatic, :osint, :justice, :request],
          &__MODULE__.forward_request_event/4,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler) end)

      assert {:ok, %{entries: []}} = JusticeClient.search_insolvency_page("25725882")

      assert [
               {:slot, @isir_source, @interval, {:ok, 0}},
               {:request, "isir.justice.cz", 503},
               {:slot, @isir_source, @interval, {:ok, retry_wait}},
               {:request, "isir.justice.cz", 200}
             ] = events()

      assert retry_wait > div(@interval, 2)

      assert_received {:request_event, %{attempt: 1, status: 503, success: false}}
      assert_received {:request_event, %{attempt: 2, status: 200, success: true}}
    end

    test "ends with the failure in hand when the limiter refuses the retry its slot" do
      test_pid = self()
      slots = :counters.new(1, [])

      put_justice_config(
        isir_reserve: fn _source, _interval_ms ->
          :counters.add(slots, 1, 1)
          send(test_pid, {:isir_event, :slot})

          if :counters.get(slots, 1) == 1,
            do: {:ok, 0},
            else: {:error, :rate_limiter_not_started}
        end
      )

      stub(answer_with([503]))

      assert {:error, {:api_error, 503}} = JusticeClient.search_insolvency_page("25725882")
      assert events() == [:slot, {:request, "isir.justice.cz", 503}, :slot]
    end
  end

  describe "Clients.ISIR" do
    test "takes its slots from the same ISIR source, one per request", %{
      test_source: test_source
    } do
      inject_limiter(test_source)
      stub(answer_with([:page]))

      assert {:ok, %{proceedings: [], stated_count: 0}} = ISIR.search_by_ico("25725882")
      # The detail page is not a proceeding; only its slot matters here.
      _detail = ISIR.get_proceeding_details("KSPH 45 INS 12345/2023")

      assert [
               {:slot, @isir_source, @interval, {:ok, 0}},
               {:request, "isir.justice.cz", 200},
               {:slot, @isir_source, @interval, {:ok, detail_wait}},
               {:request, "isir.justice.cz", 200}
             ] = events()

      assert detail_wait > div(@interval, 2)
    end
  end

  @doc false
  def forward_request_event(_event, _measurements, metadata, test_pid) do
    send(test_pid, {:request_event, metadata})
  end

  # JusticeClient's configuration with `overrides` merged in; OfflineCase puts
  # the previous configuration back when the test exits.
  defp put_justice_config(overrides) do
    config = Application.get_env(:prismatic, JusticeClient, [])
    Application.put_env(:prismatic, JusticeClient, Keyword.merge(config, overrides))
  end

  # ISIR interval @interval; each slot is asked of the real limiter on
  # `test_source`, reported, and handed to JusticeClient as a wait of zero.
  defp inject_limiter(test_source) do
    test_pid = self()

    put_justice_config(
      isir_rate_limit_ms: @interval,
      isir_reserve: fn source, interval_ms ->
        granted = RateLimiter.reserve(test_source, interval_ms)
        send(test_pid, {:isir_event, {:slot, source, interval_ms, granted}})
        {:ok, 0}
      end
    )
  end

  # Answers the n-th ISIR request with the n-th entry of `answers` (the last
  # one from then on): `:page` is a result page stating zero debtors, an
  # integer an empty response with that status. Every request is reported.
  defp answer_with(answers) do
    test_pid = self()
    served = :counters.new(1, [])

    fn conn ->
      :counters.add(served, 1, 1)
      answer = Enum.at(answers, :counters.get(served, 1) - 1, List.last(answers))

      case answer do
        :page ->
          send(test_pid, {:isir_event, {:request, conn.host, 200}})
          Req.Test.html(conn, Fixtures.isir(@zero_debtors))

        status when is_integer(status) ->
          send(test_pid, {:isir_event, {:request, conn.host, status}})
          Plug.Conn.send_resp(conn, status, "")
      end
    end
  end

  # The events reported so far, in order.
  defp events do
    receive do
      {:isir_event, event} -> [event | events()]
    after
      0 -> []
    end
  end

  # Takes the limiter down for one test. The application's one is brought
  # back afterwards, so the rest of the suite still finds it; the one this
  # module's setup started is simply stopped.
  defp stop_rate_limiter do
    if application_limiter?() do
      :ok = Supervisor.terminate_child(@osint_supervisor, RateLimiter)

      on_exit(fn ->
        {:ok, _pid} = Supervisor.restart_child(@osint_supervisor, RateLimiter)
      end)
    else
      :ok = stop_supervised(RateLimiter)
    end
  end

  defp application_limiter? do
    case Process.whereis(@osint_supervisor) do
      nil ->
        false

      supervisor ->
        supervisor
        |> Supervisor.which_children()
        |> Enum.any?(&match?({RateLimiter, pid, _type, _modules} when is_pid(pid), &1))
    end
  end
end
