defmodule PrismaticApi.AssetDiscovery.Analyzers.DnsAnalyzer do
  @moduledoc """
  Real DNS analysis using Erlang's :inet_res module.

  Performs synchronous DNS lookups for A, MX, and NS records.
  """

  require Logger

  @doc """
  Performs DNS analysis for a domain.

  Returns a map containing discovered DNS records:
  - a_records: IPv4 addresses
  - mx_records: Mail exchange servers
  - ns_records: Name servers
  """
  @spec analyze(String.t()) :: {:ok, map()} | {:error, term()}
  def analyze(domain) when is_binary(domain) do
    domain_charlist = String.to_charlist(domain)

    with {:ok, a_records} <- lookup_a_records(domain_charlist),
         {:ok, mx_records} <- lookup_mx_records(domain_charlist),
         {:ok, ns_records} <- lookup_ns_records(domain_charlist) do
      {:ok,
       %{
         a_records: a_records,
         mx_records: mx_records,
         ns_records: ns_records,
         discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    else
      {:error, reason} = error ->
        Logger.error("DNS analysis failed for #{domain}: #{inspect(reason)}")
        error
    end
  end

  defp lookup_a_records(domain) do
    case :inet_res.lookup(domain, :in, :a, []) do
      [] ->
        {:ok, []}

      records when is_list(records) ->
        addresses = Enum.map(records, &:inet.ntoa/1) |> Enum.map(&List.to_string/1)
        {:ok, addresses}

      error ->
        {:error, {:a_lookup_failed, error}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      {:error, {:a_lookup_exception, e}}
  end

  defp lookup_mx_records(domain) do
    case :inet_res.lookup(domain, :in, :mx, []) do
      [] ->
        {:ok, []}

      records when is_list(records) ->
        mx_servers =
          records
          |> Enum.map(fn {_priority, server} -> List.to_string(server) end)
          |> Enum.uniq()

        {:ok, mx_servers}

      error ->
        {:error, {:mx_lookup_failed, error}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      {:error, {:mx_lookup_exception, e}}
  end

  defp lookup_ns_records(domain) do
    case :inet_res.lookup(domain, :in, :ns, []) do
      [] ->
        {:ok, []}

      records when is_list(records) ->
        ns_servers = Enum.map(records, &List.to_string/1) |> Enum.uniq()
        {:ok, ns_servers}

      error ->
        {:error, {:ns_lookup_failed, error}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      {:error, {:ns_lookup_exception, e}}
  end
end
