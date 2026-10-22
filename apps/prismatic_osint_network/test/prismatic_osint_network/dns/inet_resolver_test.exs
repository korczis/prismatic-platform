defmodule PrismaticOsintNetwork.DNS.InetResolverTest do
  @moduledoc """
  Drives `PrismaticOsintNetwork.DNS.InetResolver` through the real OTP resolver
  against a nameserver on a local UDP socket (GitLab #1263).

  `:inet_res.lookup/3` returns `[]` for NXDOMAIN, an empty answer, a refusing
  server and a timeout alike; these tests pin that `InetResolver` keeps the four
  apart and filters the answer section by type. Queries go only to the local
  socket, selected through the `:inet_res_options` application env, hence
  `async: false`.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintNetwork.DNS
  alias PrismaticOsintNetwork.DNS.InetResolver

  @app :prismatic_osint_network

  # DNS RCODE values (RFC 1035 section 4.1.1).
  @rcode_noerror 0
  @rcode_nxdomain 3
  @rcode_refused 5

  setup do
    {:ok, socket} = :gen_udp.open(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(socket)

    server = spawn_link(fn -> serve(socket) end)
    :ok = :gen_udp.controlling_process(socket, server)

    previous = Application.fetch_env(@app, :inet_res_options)
    options = [nameservers: [{{127, 0, 0, 1}, port}], timeout: 300, retry: 1]
    Application.put_env(@app, :inet_res_options, options)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(@app, :inet_res_options, value)
        :error -> Application.delete_env(@app, :inet_res_options)
      end
    end)

    :ok
  end

  test "an answer yields the record data of the requested type only" do
    # The reply carries an A record and a CNAME record; only the A data is kept.
    assert {:ok, [{192, 0, 2, 7}]} = InetResolver.resolve(~c"host.ns.example", :in, :a)
  end

  test "NXDOMAIN is {:error, :nxdomain}, not an empty answer" do
    assert {:error, :nxdomain} = InetResolver.resolve(~c"nx.ns.example", :in, :a)
  end

  test "an answer without records of the type is {:ok, []}" do
    assert {:ok, []} = InetResolver.resolve(~c"empty.ns.example", :in, :a)
  end

  test "a refusing server is {:error, :refused}" do
    assert {:error, :refused} = InetResolver.resolve(~c"refused.ns.example", :in, :a)
  end

  test "a server that never answers is {:error, :timeout}" do
    assert {:error, :timeout} = InetResolver.resolve(~c"silent.ns.example", :in, :a)
  end

  test "DNS.lookup/2 through InetResolver keeps a dead resolver apart from no records" do
    previous = Application.fetch_env(@app, :dns_resolver)
    Application.put_env(@app, :dns_resolver, InetResolver)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(@app, :dns_resolver, value)
        :error -> Application.delete_env(@app, :dns_resolver)
      end
    end)

    assert {:ok, ["192.0.2.7"]} = DNS.lookup("host.ns.example", :a)
    assert {:error, :no_records} = DNS.lookup("nx.ns.example", :a)
    assert {:error, :no_records} = DNS.lookup("empty.ns.example", :a)
    assert {:error, {:resolver, :refused}} = DNS.lookup("refused.ns.example", :a)
    assert {:error, {:resolver, :timeout}} = DNS.lookup("silent.ns.example", :a)
  end

  # Answers each query by the first label of its name: `nx` NXDOMAIN, `refused`
  # REFUSED, `empty` no records, `silent` no reply at all, anything else an A
  # record plus a CNAME record.
  defp serve(socket) do
    {:ok, {address, port, packet}} = :gen_udp.recv(socket, 0)
    {:ok, query} = :inet_dns.decode(packet)
    [question] = :inet_dns.msg(query, :qdlist)
    name = :inet_dns.dns_query(question, :domain)

    case reply_for(name) do
      :silent ->
        :ok

      {rcode, answers} ->
        header = :inet_dns.make_header(:inet_dns.msg(query, :header), qr: true, rcode: rcode)
        reply = :inet_dns.make_msg(query, header: header, anlist: answers)
        :ok = :gen_udp.send(socket, address, port, :inet_dns.encode(reply))
    end

    serve(socket)
  end

  defp reply_for(~c"nx." ++ _rest), do: {@rcode_nxdomain, []}
  defp reply_for(~c"refused." ++ _rest), do: {@rcode_refused, []}
  defp reply_for(~c"empty." ++ _rest), do: {@rcode_noerror, []}
  defp reply_for(~c"silent." ++ _rest), do: :silent

  defp reply_for(name) do
    answers = [
      :inet_dns.make_rr(domain: name, type: :a, class: :in, ttl: 60, data: {192, 0, 2, 7}),
      :inet_dns.make_rr(domain: name, type: :cname, class: :in, ttl: 60, data: ~c"alias.example")
    ]

    {@rcode_noerror, answers}
  end
end
