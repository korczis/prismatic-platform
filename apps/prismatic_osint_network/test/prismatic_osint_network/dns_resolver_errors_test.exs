defmodule PrismaticOsintNetwork.DNSResolverErrorsTest do
  @moduledoc """
  Offline regression coverage for DNS resolver failures (GitLab #1263).

  `DNS` used to resolve through `:inet_res.lookup/3`, which returns `[]` for
  NXDOMAIN, an empty answer, a timeout and a refusing server alike, and then
  mapped every lookup error to `[]` again. A dead resolver therefore read as "the
  domain has no assets": `analyze/2` returned `{:ok, %{a_records: [], ...}}` and
  brute force reported zero subdomains. These tests pin the distinct outcomes.

  Every lookup goes through `PrismaticOsintNetwork.Test.DNSFixtureResolver` (or a
  slow resolver defined here); no DNS query or crt.sh request leaves the
  process. The resolver is selected through the application env, hence
  `async: false`.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticOsintNetwork.DNS
  alias PrismaticOsintNetwork.Test.DNSFixtureResolver

  defmodule SlowResolver do
    @moduledoc "Answers only after far longer than the probe timeout the tests use."
    @behaviour PrismaticOsintNetwork.DNS.Resolver

    @impl true
    def resolve(_name, _class, _type) do
      Process.sleep(2_000)
      {:ok, []}
    end
  end

  @record_types [:a, :aaaa, :mx, :ns, :txt, :cname, :soa]

  # No subdomain discovery (so no crt.sh) and no DNSSEC stub in the way.
  @records_only [include_subdomains: false, verify_dnssec: false]

  # Names under the reserved `.example` TLD (RFC 2606) and addresses from the
  # documentation ranges (RFC 5737, RFC 3849).
  @clean_soa {~c"ns1.clean.example", ~c"admin.clean.example", 2026, 7200, 3600, 86_400, 300}

  @clean_records %{
    {"clean.example", :a} => [{192, 0, 2, 10}],
    {"clean.example", :aaaa} => [{0x2001, 0x0DB8, 0, 0, 0, 0, 0, 1}],
    {"clean.example", :mx} => [{10, ~c"mail.clean.example"}],
    {"clean.example", :ns} => [~c"ns1.clean.example", ~c"ns2.clean.example"],
    {"clean.example", :txt} => [[~c"v=spf1 -all"]],
    {"clean.example", :soa} => [@clean_soa]
  }

  defp install(fixture), do: on_exit(DNSFixtureResolver.install(fixture))

  describe "analyze/2 with a resolver that does not answer" do
    test "a resolver timing out on every lookup is an error, not an empty domain" do
      install(%{default: {:error, :timeout}})

      result = DNS.analyze("dead.example", @records_only)

      refute match?({:ok, _}, result)
      expected = Map.new(@record_types, &{&1, :timeout})
      assert {:error, {:dns_unreachable, ^expected}} = result
    end

    test "a refusing resolver is an error with its reason per record type" do
      install(%{errors: %{"refused.example" => :refused}})

      assert {:error, {:dns_unreachable, errors}} = DNS.analyze("refused.example", @records_only)
      assert errors == Map.new(@record_types, &{&1, :refused})
    end

    test "a domain that does not exist is :nxdomain" do
      install(%{default: {:error, :nxdomain}})

      assert {:error, :nxdomain} = DNS.analyze("missing.example", @records_only)
    end

    test "NXDOMAIN outranks timeouts on other record types" do
      # NXDOMAIN is an authoritative answer for the name; a timeout on another
      # type cannot make the name exist.
      install(%{
        errors: %{{"gone.example", :mx} => :timeout, {"gone.example", :txt} => :timeout}
      })

      capture_log(fn ->
        assert {:error, :nxdomain} = DNS.analyze("gone.example", @records_only)
      end)
    end
  end

  describe "analyze/2 with partial answers" do
    test "some record types failing degrades the analysis and lists each failure" do
      install(%{
        records: %{{"partial.example", :a} => [{192, 0, 2, 20}]},
        errors: %{{"partial.example", :mx} => :timeout, {"partial.example", :txt} => :servfail}
      })

      assert {:ok, analysis} = DNS.analyze("partial.example", @records_only)
      assert analysis.a_records == ["192.0.2.20"]
      assert analysis.mx_records == []
      assert analysis.txt_records == []
      assert analysis.degraded == true
      assert analysis.record_errors == %{mx: :timeout, txt: :servfail}
    end

    test "record failures and subdomain failures both mark the analysis degraded" do
      install(%{
        records: %{{"apex.example", :a} => [{192, 0, 2, 30}]},
        errors: %{{"apex.example", :mx} => :timeout, "www.apex.example" => :timeout}
      })

      opts = [techniques: [:brute_force], wordlist: ["www"], verify_dnssec: false]

      capture_log(fn ->
        assert {:ok, analysis} = DNS.analyze("apex.example", opts)
        assert analysis.record_errors == %{mx: :timeout}
        assert analysis.subdomains == []
        assert analysis.subdomain_errors == [brute_force: {:brute_force, :resolver_unavailable}]
        assert analysis.degraded == true
      end)
    end
  end

  describe "analyze/2 with a clean answer" do
    test "populates every record type and is not degraded" do
      install(%{records: @clean_records})

      assert {:ok, analysis} = DNS.analyze("clean.example", @records_only)

      assert analysis.a_records == ["192.0.2.10"]
      assert analysis.aaaa_records == ["2001:db8::1"]
      assert analysis.mx_records == [%{priority: 10, value: "mail.clean.example"}]
      assert analysis.ns_records == ["ns1.clean.example", "ns2.clean.example"]
      assert analysis.txt_records == ["v=spf1 -all"]

      assert analysis.soa_record == %{
               mname: "ns1.clean.example",
               rname: "admin.clean.example",
               serial: 2026,
               refresh: 7200,
               retry: 3600,
               expire: 86_400,
               minimum: 300
             }

      assert analysis.degraded == false
      assert analysis.record_errors == %{}
    end

    test "a record type the domain does not have is an empty list, not an error" do
      install(%{records: @clean_records})

      assert {:ok, analysis} = DNS.analyze("clean.example", @records_only)
      assert analysis.cname_records == []
      refute Map.has_key?(analysis.record_errors, :cname)
    end
  end

  describe "lookup/2" do
    test "a resolver failure is a typed resolver error" do
      install(%{default: {:error, :timeout}})

      assert {:error, {:resolver, :timeout}} = DNS.lookup("dead.example", :a)
    end

    test "NXDOMAIN and an empty answer are :no_records" do
      install(%{records: @clean_records})

      assert {:error, :no_records} = DNS.lookup("missing.example", :a)
      assert {:error, :no_records} = DNS.lookup("clean.example", :cname)
    end

    test "an answer is formatted per record type" do
      install(%{records: @clean_records})

      assert {:ok, ["192.0.2.10"]} = DNS.lookup("clean.example", :a)
      mx = [%{priority: 10, value: "mail.clean.example"}]
      assert {:ok, ^mx} = DNS.lookup("clean.example", :mx)
    end
  end

  describe "brute-force subdomain discovery" do
    test "every probe failing is a technique error, not zero subdomains" do
      install(%{default: {:error, :timeout}})

      opts = [techniques: [:brute_force], wordlist: ["www", "mail", "api"]]

      capture_log(fn ->
        assert {:ok, report} = DNS.discover_subdomains_report("dead.example", opts)
        assert report.completed == []
        assert report.errors == [brute_force: {:brute_force, :resolver_unavailable}]
        assert report.degraded == true

        result = DNS.discover_subdomains("dead.example", opts)

        refute match?({:ok, []}, result)
        expected = {:brute_force, :resolver_unavailable}
        assert {:error, {:subdomain_discovery_failed, [brute_force: ^expected]}} = result
      end)
    end

    test "every probe killed at the probe timeout is a technique error" do
      on_exit(DNSFixtureResolver.install(%{}))
      Application.put_env(:prismatic_osint_network, :dns_resolver, SlowResolver)

      opts = [techniques: [:brute_force], wordlist: ["www", "mail"], probe_timeout: 50]

      capture_log(fn ->
        assert {:ok, report} = DNS.discover_subdomains_report("slow.example", opts)
        assert report.errors == [brute_force: {:brute_force, :resolver_unavailable}]
        assert report.degraded == true
      end)
    end

    test "probes the resolver answered with NXDOMAIN are misses: a trusted empty answer" do
      install(%{default: {:error, :nxdomain}})

      opts = [techniques: [:brute_force], wordlist: ["www", "mail"]]

      assert {:ok, report} = DNS.discover_subdomains_report("quiet.example", opts)
      assert report.completed == [:brute_force]
      assert report.errors == []
      assert report.degraded == false
      assert {:ok, []} = DNS.discover_subdomains("quiet.example", opts)
    end

    test "some probes failing keeps the found subdomains and degrades the report" do
      install(%{
        records: %{{"www.mixed.example", :a} => [{192, 0, 2, 40}]},
        errors: %{"mail.mixed.example" => :timeout}
      })

      opts = [techniques: [:brute_force], wordlist: ["www", "mail", "api"]]
      counts = %{answered: 2, resolver_errors: 1, timed_out: 0}

      log =
        capture_log(fn ->
          assert {:ok, report} = DNS.discover_subdomains_report("mixed.example", opts)
          assert report.subdomains == ["www.mixed.example"]
          assert report.completed == []
          assert report.errors == [brute_force: {:brute_force, {:incomplete, counts}}]
          assert report.degraded == true

          assert {:ok, ["www.mixed.example"]} = DNS.discover_subdomains("mixed.example", opts)
        end)

      assert log =~ "brute_force"
    end

    test "misses among failed probes are not a trusted empty answer" do
      # One probe answered NXDOMAIN, the other two timed out: two thirds of the
      # wordlist was never checked, so "no subdomains" cannot be reported.
      install(%{
        errors: %{"mail.flaky.example" => :timeout, "api.flaky.example" => :timeout}
      })

      opts = [techniques: [:brute_force], wordlist: ["www", "mail", "api"]]
      counts = %{answered: 1, resolver_errors: 2, timed_out: 0}

      capture_log(fn ->
        assert {:ok, report} = DNS.discover_subdomains_report("flaky.example", opts)
        assert report.subdomains == []
        assert report.errors == [brute_force: {:brute_force, {:incomplete, counts}}]
        assert report.degraded == true

        result = DNS.discover_subdomains("flaky.example", opts)

        refute match?({:ok, []}, result)
        expected = {:brute_force, {:incomplete, counts}}
        assert {:error, {:subdomain_discovery_failed, [brute_force: ^expected]}} = result
      end)
    end

    test "a partly answered brute force degrades analyze/2" do
      install(%{
        records: %{{"apex2.example", :a} => [{192, 0, 2, 50}]},
        errors: %{"mail.apex2.example" => :timeout}
      })

      opts = [techniques: [:brute_force], wordlist: ["www", "mail"], verify_dnssec: false]

      capture_log(fn ->
        assert {:ok, analysis} = DNS.analyze("apex2.example", opts)
        assert analysis.subdomains == []
        assert analysis.degraded == true

        assert [brute_force: {:brute_force, {:incomplete, %{resolver_errors: 1}}}] =
                 analysis.subdomain_errors
      end)
    end
  end

  describe "get_history/2" do
    test "an unconfigured source is an error, not an empty history" do
      previous = Application.fetch_env(:prismatic_osint_sources, :securitytrails)
      Application.put_env(:prismatic_osint_sources, :securitytrails, api_key: nil)

      on_exit(fn ->
        case previous do
          {:ok, value} -> Application.put_env(:prismatic_osint_sources, :securitytrails, value)
          :error -> Application.delete_env(:prismatic_osint_sources, :securitytrails)
        end
      end)

      result = DNS.get_history("history.example", type: "a")

      refute match?({:ok, []}, result)
      assert {:error, {:securitytrails, :missing_api_key}} = result
    end
  end
end
