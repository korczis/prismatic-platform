defmodule PrismaticPerimeterWeb.Discovery.Enhanced.ReverseDNS do
  @moduledoc """
  Reverse DNS lookup integration for Phase 5 enhanced discovery.

  Performs PTR record lookups to resolve IP addresses back to hostnames.
  Provides infrastructure mapping and hostname verification.
  """

  require Logger

  @doc """
  Perform reverse DNS lookups for IP addresses from DNS analysis.

  Returns {:ok, reverse_dns_data} with PTR mappings or {:error, reason}.
  """
  @spec analyze_reverse_dns(map(), keyword()) :: {:ok, map()} | {:error, atom()}
  def analyze_reverse_dns(dns_data, opts \\ []) do
    request_id = Keyword.get(opts, :request_id)
    a_records = Map.get(dns_data, :a_records, [])

    Logger.debug("[ReverseDNS] Analyzing reverse DNS for #{length(a_records)} IP addresses",
      request_id: request_id
    )

    if a_records == [] do
      Logger.warning("[ReverseDNS] ❌ No A records for reverse DNS lookup")
      {:error, :no_ip_addresses}
    else
      case lookup_reverse_dns_bulk(a_records) do
        {:ok, reverse_dns_results} ->
          reverse_dns_data = %{
            ip_count: length(a_records),
            reverse_dns_results: reverse_dns_results,
            analyzed_at: DateTime.utc_now(),
            source: "inet_res_ptr"
          }

          Logger.info("[ReverseDNS] ✅ Reverse DNS analysis complete for #{length(a_records)} IPs")
          {:ok, reverse_dns_data}

        {:error, reason} ->
          Logger.warning("[ReverseDNS] ❌ Reverse DNS analysis failed: #{inspect(reason)}")
          {:error, :reverse_dns_failed}
      end
    end
  end

  # Private functions

  @spec lookup_reverse_dns_bulk([String.t()]) :: {:ok, [map()]} | {:error, term()}
  defp lookup_reverse_dns_bulk(ip_addresses) do
    reverse_dns_results =
      ip_addresses
      |> Enum.take(10)  # Limit to 10 IPs to avoid overwhelming DNS servers
      |> Enum.map(&lookup_single_reverse_dns/1)
      |> Enum.reject(&is_nil/1)

    if reverse_dns_results == [] do
      {:error, :all_lookups_failed}
    else
      {:ok, reverse_dns_results}
    end
  end

  @spec lookup_single_reverse_dns(String.t()) :: map() | nil
  defp lookup_single_reverse_dns(ip_address) do
    case perform_ptr_lookup(ip_address) do
      {:ok, ptr_records} ->
        %{
          ip_address: ip_address,
          ptr_records: ptr_records,
          primary_hostname: extract_primary_hostname(ptr_records),
          lookup_status: "success"
        }

      {:error, reason} ->
        Logger.debug("[ReverseDNS] Failed PTR lookup for #{ip_address}: #{inspect(reason)}")
        %{
          ip_address: ip_address,
          ptr_records: [],
          primary_hostname: nil,
          lookup_status: "failed",
          error: format_error(reason)
        }
    end
  rescue
    _ ->
      Logger.debug("[ReverseDNS] Exception during PTR lookup for #{ip_address}")
      nil
  end

  @spec perform_ptr_lookup(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  defp perform_ptr_lookup(ip_address) do
    # Convert IP to reverse DNS format (e.g., 1.2.3.4 -> 4.3.2.1.in-addr.arpa)
    reverse_domain = build_reverse_domain(ip_address)

    case :inet_res.lookup(String.to_charlist(reverse_domain), :in, :ptr) do
      [] ->
        {:error, :no_ptr_records}

      ptr_records when is_list(ptr_records) ->
        hostnames = Enum.map(ptr_records, &List.to_string/1)
        {:ok, hostnames}
    end
  rescue
    exception ->
      {:error, exception}
  end

  @spec build_reverse_domain(String.t()) :: String.t()
  defp build_reverse_domain(ip_address) do
    case String.split(ip_address, ".") do
      [a, b, c, d] ->
        # IPv4 reverse DNS: reverse octets + .in-addr.arpa
        "#{d}.#{c}.#{b}.#{a}.in-addr.arpa"

      _ ->
        # Invalid IP format
        "invalid.in-addr.arpa"
    end
  end

  @spec extract_primary_hostname([String.t()]) :: String.t() | nil
  defp extract_primary_hostname([]), do: nil
  defp extract_primary_hostname([first_hostname | _]), do: first_hostname

  @spec format_error(term()) :: String.t()
  defp format_error(:no_ptr_records), do: "No PTR records found"
  defp format_error(reason), do: "Unknown error: #{inspect(reason)}"
end