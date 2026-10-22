defmodule PrismaticOsintNetwork.DNSCTLogsTest do
  @moduledoc """
  Offline regression coverage for certificate-transparency subdomain discovery
  (GitLab #1263).

  Req decodes crt.sh's `application/json` answer into a list, so the old
  `body when is_binary(body)` match never fired and CT enumeration always
  returned `{:ok, []}`. Every failure (HTTP status, transport error, unreadable
  body) was also turned into `{:ok, []}`, which reads the same as "no
  subdomains". These tests pin the decoded-list path, the binary path, and the
  typed errors.

  No crt.sh request leaves the process: it is routed to a `Req.Test` stub through
  the `:ct_logs_req_options` application env. No DNS query leaves it either: the
  two `analyze/2` tests resolve the fixture domain's apex records through
  `PrismaticOsintNetwork.Test.DNSFixtureResolver` (a real resolver answers
  NXDOMAIN for a reserved name, which is now an error). Both envs are global,
  hence `async: false`.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticOsintNetwork.DNS
  alias PrismaticOsintNetwork.Test.DNSFixtureResolver

  @stub PrismaticOsintNetwork.DNS.CTLogs
  @env_key :ct_logs_req_options

  # A reserved TLD (RFC 2606), so a request that escaped the stub could never
  # return these fixture names.
  @domain "ctlogs-fixture.example"

  @entries [
    %{"name_value" => "www.ctlogs-fixture.example\nmail.ctlogs-fixture.example"},
    %{"name_value" => "api.ctlogs-fixture.example"},
    %{"name_value" => "ctlogs-fixture.example"},
    %{"name_value" => "www.unrelated.example"}
  ]

  @expected [
    "api.ctlogs-fixture.example",
    "mail.ctlogs-fixture.example",
    "www.ctlogs-fixture.example"
  ]

  setup do
    previous = Application.fetch_env(:prismatic_osint_network, @env_key)

    stubbed = [plug: {Req.Test, @stub}, retry: false]
    Application.put_env(:prismatic_osint_network, @env_key, stubbed)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:prismatic_osint_network, @env_key, value)
        :error -> Application.delete_env(:prismatic_osint_network, @env_key)
      end
    end)

    # TEST-NET-1 address (RFC 5737) for the fixture domain's apex.
    on_exit(DNSFixtureResolver.install(%{records: %{{@domain, :a} => [{192, 0, 2, 10}]}}))

    :ok
  end

  defp ct_only(opts \\ []), do: Keyword.merge([techniques: [:ct_logs]], opts)

  describe "successful crt.sh answers" do
    test "extracts subdomains from a body Req decoded into a list" do
      Req.Test.stub(@stub, fn conn ->
        send(self(), {:ct_request, conn.query_string})
        Req.Test.json(conn, @entries)
      end)

      assert {:ok, @expected} = DNS.discover_subdomains(@domain, ct_only())

      assert_received {:ct_request, query}
      assert URI.decode_query(query) == %{"q" => "%.#{@domain}", "output" => "json"}
    end

    test "extracts subdomains from a JSON body served as a binary" do
      Req.Test.stub(@stub, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("text/plain")
        |> Plug.Conn.send_resp(200, Jason.encode!(@entries))
      end)

      assert {:ok, @expected} = DNS.discover_subdomains(@domain, ct_only())
    end

    test "wildcard SANs name the zone below them and case does not hide matches" do
      Req.Test.stub(@stub, fn conn ->
        Req.Test.json(conn, [
          %{"name_value" => "*.ctlogs-fixture.example\n*.dev.ctlogs-fixture.example"},
          %{"name_value" => "WWW.ctlogs-fixture.example"}
        ])
      end)

      assert {:ok, ["dev.ctlogs-fixture.example", "www.ctlogs-fixture.example"]} =
               DNS.discover_subdomains("CTLogs-Fixture.EXAMPLE", ct_only())
    end

    test "a report of a successful technique is not degraded" do
      Req.Test.stub(@stub, fn conn -> Req.Test.json(conn, @entries) end)

      assert {:ok, report} = DNS.discover_subdomains_report(@domain, ct_only())
      assert report.subdomains == @expected
      assert report.completed == [:ct_logs]
      assert report.errors == []
      assert report.degraded == false
    end
  end

  describe "crt.sh failures are typed errors, never an empty answer" do
    test "a non-200 status" do
      Req.Test.stub(@stub, fn conn -> Plug.Conn.send_resp(conn, 503, "busy") end)

      result = DNS.discover_subdomains(@domain, ct_only())

      refute match?({:ok, []}, result)
      expected = {:ct_logs, {:http_status, 503}}
      assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
    end

    test "a transport error" do
      Req.Test.stub(@stub, fn conn -> Req.Test.transport_error(conn, :econnrefused) end)

      result = DNS.discover_subdomains(@domain, ct_only())

      refute match?({:ok, []}, result)
      expected = {:ct_logs, {:transport, :econnrefused}}
      assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
    end

    test "a stale pooled-connection response is a transport error, not a crash" do
      # Finch 0.23 can leave the response of a timed-out HTTP/1 request on a pooled
      # connection. The next request on it (often Req's own retry after the
      # timeout) then raises CaseClauseError on the stale `{:status, ref, status}`
      # entry. Observed live against crt.sh: a 10 s receive timeout followed by a
      # 502 crashed DNS.analyze/2.
      stale = {:status, make_ref(), 502}

      Req.Test.stub(@stub, fn _conn -> raise CaseClauseError, term: stale end)

      result = DNS.discover_subdomains(@domain, ct_only())

      refute match?({:ok, []}, result)
      expected = {:ct_logs, {:transport, {:stale_connection_response, stale}}}
      assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
    end

    test "a pool checkout timeout raised by the client is a transport error, not a crash" do
      # Finch 0.23 reraises a NimblePool checkout timeout as RuntimeError.
      message = "Finch was unable to provide a connection within the timeout"

      Req.Test.stub(@stub, fn _conn -> raise message end)

      result = DNS.discover_subdomains(@domain, ct_only())

      refute match?({:ok, []}, result)
      expected = {:ct_logs, {:transport, {:client_raised, message}}}
      assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
    end

    test "a truncated body served as application/json is an invalid body" do
      Req.Test.stub(@stub, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, ~s([{"name_value": "www.ctlogs))
      end)

      result = DNS.discover_subdomains(@domain, ct_only())

      refute match?({:ok, []}, result)
      expected = {:ct_logs, :invalid_body}
      assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
    end

    test "a body that is a map, not a list of certificates" do
      Req.Test.stub(@stub, fn conn -> Req.Test.json(conn, %{"error" => "rate limited"}) end)

      result = DNS.discover_subdomains(@domain, ct_only())

      refute match?({:ok, []}, result)
      expected = {:ct_logs, :invalid_body}
      assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
    end

    test "a binary body that is not JSON" do
      Req.Test.stub(@stub, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("text/html")
        |> Plug.Conn.send_resp(200, "<html>maintenance</html>")
      end)

      result = DNS.discover_subdomains(@domain, ct_only())

      refute match?({:ok, []}, result)
      expected = {:ct_logs, :invalid_body}
      assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
    end

    test "a list holding an entry without a name_value string" do
      Req.Test.stub(@stub, fn conn ->
        Req.Test.json(conn, [%{"name_value" => "www.#{@domain}"}, %{"id" => 1}])
      end)

      result = DNS.discover_subdomains(@domain, ct_only())

      refute match?({:ok, []}, result)
      expected = {:ct_logs, :invalid_body}
      assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
    end
  end

  describe "discover_subdomains/2 with failing techniques" do
    test "returns an error instead of raising MatchError when every technique fails" do
      Req.Test.stub(@stub, fn conn -> Plug.Conn.send_resp(conn, 500, "") end)

      result =
        try do
          DNS.discover_subdomains(@domain, ct_only())
        rescue
          error in MatchError -> flunk("discover_subdomains raised #{inspect(error)}")
        end

      assert {:error, {:subdomain_discovery_failed, _errors}} = result
    end

    test "an unknown technique is an error, not an empty answer" do
      result = DNS.discover_subdomains(@domain, techniques: [:carrier_pigeon])

      refute match?({:ok, []}, result)
      expected = {:unknown_technique, :carrier_pigeon}
      assert {:error, {:subdomain_discovery_failed, [carrier_pigeon: ^expected]}} = result
    end

    test "a partial failure keeps the other results, logs the failure, and is degraded" do
      Req.Test.stub(@stub, fn conn -> Plug.Conn.send_resp(conn, 503, "busy") end)

      # An empty wordlist lets brute force complete without a DNS query.
      opts = [techniques: [:ct_logs, :brute_force], wordlist: []]

      log =
        capture_log(fn ->
          assert {:ok, report} = DNS.discover_subdomains_report(@domain, opts)
          assert report.degraded == true
          assert report.completed == [:brute_force]
          assert report.errors == [ct_logs: {:ct_logs, {:http_status, 503}}]
          assert report.skipped == []
        end)

      assert log =~ "ct_logs"
      assert log =~ "http_status"
    end

    test "an empty answer with a failed technique is an error, not an empty list" do
      Req.Test.stub(@stub, fn conn -> Plug.Conn.send_resp(conn, 503, "busy") end)

      # Brute force completes with nothing found while CT logs failed: the empty
      # list would hide the failure.
      opts = [techniques: [:ct_logs, :brute_force], wordlist: []]

      capture_log(fn ->
        result = DNS.discover_subdomains(@domain, opts)

        refute match?({:ok, []}, result)
        expected = {:ct_logs, {:http_status, 503}}
        assert {:error, {:subdomain_discovery_failed, [ct_logs: ^expected]}} = result
      end)
    end

    test "a partial failure with results returns them and logs the failure" do
      Req.Test.stub(@stub, fn conn -> Req.Test.json(conn, @entries) end)

      opts = [techniques: [:ct_logs, :carrier_pigeon]]

      log =
        capture_log(fn ->
          assert {:ok, @expected} = DNS.discover_subdomains(@domain, opts)
        end)

      assert log =~ "carrier_pigeon"
    end

    test "analyze/2 marks a failed subdomain technique as degraded" do
      Req.Test.stub(@stub, fn conn -> Plug.Conn.send_resp(conn, 503, "busy") end)

      opts = [techniques: [:ct_logs], verify_dnssec: false]

      capture_log(fn ->
        assert {:ok, analysis} = DNS.analyze(@domain, opts)
        assert analysis.subdomains == []
        assert analysis.degraded == true
        assert analysis.subdomain_errors == [ct_logs: {:ct_logs, {:http_status, 503}}]
      end)
    end

    test "analyze/2 without subdomain discovery is not degraded" do
      opts = [include_subdomains: false, verify_dnssec: false]

      assert {:ok, analysis} = DNS.analyze(@domain, opts)
      assert analysis.subdomains == []
      assert analysis.degraded == false
      assert analysis.subdomain_errors == []
    end

    test "no technique requested is an error, not an empty answer" do
      assert {:error, {:no_discovery_technique_ran, []}} =
               DNS.discover_subdomains(@domain, techniques: [])
    end

    test "an unconfigured source is skipped and alone is an error, not an empty answer" do
      previous = Application.fetch_env(:prismatic_osint_sources, :securitytrails)
      Application.put_env(:prismatic_osint_sources, :securitytrails, api_key: nil)

      on_exit(fn ->
        case previous do
          {:ok, value} -> Application.put_env(:prismatic_osint_sources, :securitytrails, value)
          :error -> Application.delete_env(:prismatic_osint_sources, :securitytrails)
        end
      end)

      assert {:ok, report} = DNS.discover_subdomains_report(@domain, techniques: [:api])
      assert report.skipped == [api: {:securitytrails, :not_configured}]
      assert report.degraded == false

      skipped = [api: {:securitytrails, :not_configured}]

      assert {:error, {:no_discovery_technique_ran, ^skipped}} =
               DNS.discover_subdomains(@domain, techniques: [:api])
    end
  end
end
