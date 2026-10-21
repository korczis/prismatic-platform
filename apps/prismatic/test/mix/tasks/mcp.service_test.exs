defmodule Mix.Tasks.Mcp.ServiceTest do
  @moduledoc """
  Tests for the `mix mcp.service` health probe.

  The task probes an MCP server running in another OS process and does not boot
  the :prismatic application. It used to start `Prismatic.Finch` lazily with its
  own pool options, which made it a second, unsupervised owner of a name that
  belongs to the application's supervision tree. The probe now goes through
  `Req`, whose `Req.Finch` pool is supervised by the :req application.

  Every request is served by `Req.Test`; no test opens a socket.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Mcp.Service

  @stub __MODULE__
  @req_options [plug: {Req.Test, @stub}]
  @source_path Path.expand("../../../lib/mix/tasks/mcp.service.ex", __DIR__)

  describe "check_health/1" do
    test "decodes the JSON payload of a 200 and reports a non-200 as a typed error" do
      Req.Test.stub(@stub, fn conn ->
        Req.Test.json(conn, %{"status" => "ok", "tools" => 3})
      end)

      assert {:ok, %{"status" => "ok", "tools" => 3}} = Service.check_health(@req_options)

      Req.Test.stub(@stub, fn conn ->
        Plug.Conn.send_resp(conn, 503, "service unavailable")
      end)

      assert {:error, {:http_error, 503}} = Service.check_health(@req_options)
    end

    test "reports a redirect as the first answer instead of following it" do
      Req.Test.stub(@stub, fn conn ->
        conn
        |> Plug.Conn.put_resp_header("location", "http://localhost:4000/elsewhere")
        |> Plug.Conn.send_resp(302, "")
      end)

      assert {:error, {:http_error, 302}} = Service.check_health(@req_options)
    end

    test "reports a 200 with a non-JSON body as a typed invalid_json error" do
      Req.Test.stub(@stub, fn conn ->
        Plug.Conn.send_resp(conn, 200, "<html>not json</html>")
      end)

      assert {:error, {:invalid_json, %Jason.DecodeError{}}} = Service.check_health(@req_options)
    end

    test "rejects a health URL without an http(s) scheme or host instead of raising" do
      # Finch.build/4 raises ArgumentError on such a URL; `status --json` relies on
      # check_health/1 returning an error tuple so it can still print its report.
      for url <- ["localhost:4000/api/mcp/health", "ftp://localhost/health", "http://", 42] do
        assert {:error, :invalid_url} = Service.check_health([url: url] ++ @req_options)
      end
    end
  end

  describe "probe_endpoint/2" do
    test "maps 200, non-200 and transport failures for an additional endpoint" do
      Req.Test.stub(@stub, fn conn ->
        assert conn.request_path == "/api/mcp/describe"
        Req.Test.json(conn, %{"name" => "prismatic"})
      end)

      assert :ok = Service.probe_endpoint("describe", @req_options)

      Req.Test.stub(@stub, fn conn -> Plug.Conn.send_resp(conn, 404, "") end)
      assert {:error, {:http_error, 404}} = Service.probe_endpoint("state", @req_options)

      Req.Test.stub(@stub, fn conn -> Req.Test.transport_error(conn, :econnrefused) end)

      assert {:error, %Req.TransportError{reason: :econnrefused}} =
               Service.probe_endpoint("tools", @req_options)
    end
  end

  describe "pool ownership" do
    test "the task no longer starts or dials a Finch pool of its own" do
      # Comments may explain the history; code must not reference Finch at all.
      # That covers `Finch.start_link`, `Finch.request` and a `finch:` Req option
      # such as `finch: Prismatic.Finch`, which a stubbed `plug:` request would
      # never resolve, but which raises `unknown registry` at runtime because
      # this task does not boot :prismatic.
      offending =
        @source_path
        |> File.read!()
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.reject(fn {line, _n} -> String.starts_with?(String.trim_leading(line), "#") end)
        |> Enum.filter(fn {line, _n} -> line =~ ~r/\bFinch\b|\bfinch:/ end)

      assert offending == [],
             "mcp.service.ex must neither start nor dial a Finch pool (Prismatic.Finch is " <>
               "owned by the application's supervision tree); probe through Req's own " <>
               "pool. Offending lines: #{inspect(offending)}"
    end
  end
end
