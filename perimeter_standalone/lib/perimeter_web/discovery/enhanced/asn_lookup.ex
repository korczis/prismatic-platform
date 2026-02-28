defmodule PrismaticPerimeterWeb.Discovery.Enhanced.ASNLookup do
  @moduledoc """
  ASN (Autonomous System Number) lookup integration for Phase 5 enhanced discovery.

  Uses Team Cymru DNS-based ASN lookup service for IP-to-ASN mapping.
  Provides network infrastructure and ownership information.
  """

  require Logger

  @cymru_dns_suffix ".origin.asn.cymru.com"

  @doc """
  Lookup ASN information for IP addresses from DNS analysis.

  Returns {:ok, asn_data} with ASN mapping or {:error, reason}.
  """
  @spec analyze_asn(map(), keyword()) :: {:ok, map()} | {:error, atom()}
  def analyze_asn(dns_data, opts \\ []) do
    request_id = Keyword.get(opts, :request_id)
    a_records = Map.get(dns_data, :a_records, [])

    Logger.debug("[ASNLookup] Analyzing ASN for #{length(a_records)} IP addresses",
      request_id: request_id
    )

    if a_records == [] do
      Logger.warning("[ASNLookup] ❌ No A records for ASN lookup")
      {:error, :no_ip_addresses}
    else
      case lookup_asn_bulk(a_records) do
        {:ok, asn_results} ->
          asn_data = %{
            ip_count: length(a_records),
            asn_results: asn_results,
            analyzed_at: DateTime.utc_now(),
            source: "cymru.com"
          }

          Logger.info("[ASNLookup] ✅ ASN analysis complete for #{length(a_records)} IPs")
          {:ok, asn_data}

        {:error, reason} ->
          Logger.warning("[ASNLookup] ❌ ASN analysis failed: #{inspect(reason)}")
          {:error, :asn_failed}
      end
    end
  end

  # Private functions

  @spec lookup_asn_bulk([String.t()]) :: {:ok, [map()]} | {:error, term()}
  defp lookup_asn_bulk(ip_addresses) do
    asn_results =
      ip_addresses
      |> Enum.take(10)  # Limit to 10 IPs to avoid rate limiting
      |> Enum.map(&lookup_single_asn/1)
      |> Enum.reject(&is_nil/1)

    if asn_results == [] do
      {:error, :all_lookups_failed}
    else
      {:ok, asn_results}
    end
  end

  @spec lookup_single_asn(String.t()) :: map() | nil
  defp lookup_single_asn(ip_address) do
    case perform_cymru_lookup(ip_address) do
      {:ok, asn_info} ->
        %{
          ip_address: ip_address,
          asn: asn_info.asn,
          network: asn_info.network,
          country_code: asn_info.country_code,
          registry: asn_info.registry,
          allocated: asn_info.allocated,
          as_name: asn_info.as_name
        }

      {:error, _reason} ->
        # Log debug but don't fail the entire lookup
        Logger.debug("[ASNLookup] Failed to lookup ASN for #{ip_address}")
        nil
    end
  rescue
    _ -> nil
  end

  @spec perform_cymru_lookup(String.t()) :: {:ok, map()} | {:error, term()}
  defp perform_cymru_lookup(ip_address) do
    # Reverse IP for DNS query (e.g., 1.2.3.4 becomes 4.3.2.1.origin.asn.cymru.com)
    reversed_ip = reverse_ip_address(ip_address)
    query_domain = "#{reversed_ip}#{@cymru_dns_suffix}"

    case :inet_res.lookup(String.to_charlist(query_domain), :in, :txt) do
      [] ->
        {:error, :no_txt_records}

      txt_records when is_list(txt_records) ->
        case parse_cymru_response(txt_records) do
          {:ok, asn_info} -> {:ok, asn_info}
          {:error, reason} -> {:error, reason}
        end
    end
  rescue
    exception ->
      {:error, exception}
  end

  @spec reverse_ip_address(String.t()) :: String.t()
  defp reverse_ip_address(ip_address) do
    ip_address
    |> String.split(".")
    |> Enum.reverse()
    |> Enum.join(".")
  end

  @spec parse_cymru_response([list()]) :: {:ok, map()} | {:error, term()}
  defp parse_cymru_response([first_record | _]) when is_list(first_record) do
    # Team Cymru TXT response format: "ASN | Network | Country | Registry | Allocated | AS Name"
    response_string = List.to_string(first_record)

    case String.split(response_string, " | ") do
      [asn, network, country_code, registry, allocated, as_name] ->
        {:ok, %{
          asn: String.trim(asn),
          network: String.trim(network),
          country_code: String.trim(country_code),
          registry: String.trim(registry),
          allocated: parse_allocation_date(String.trim(allocated)),
          as_name: String.trim(as_name)
        }}

      parts when length(parts) >= 4 ->
        # Fallback for different response formats
        [asn, network, country_code | rest] = parts
        {:ok, %{
          asn: String.trim(asn),
          network: String.trim(network),
          country_code: String.trim(country_code),
          registry: "unknown",
          allocated: nil,
          as_name: Enum.join(rest, " | ") |> String.trim()
        }}

      _ ->
        {:error, :invalid_cymru_format}
    end
  end
  defp parse_cymru_response(_), do: {:error, :no_valid_records}

  @spec parse_allocation_date(String.t()) :: Date.t() | nil
  defp parse_allocation_date(date_str) when byte_size(date_str) == 8 do
    # Format: YYYYMMDD
    try do
      year = String.slice(date_str, 0, 4) |> String.to_integer()
      month = String.slice(date_str, 4, 2) |> String.to_integer()
      day = String.slice(date_str, 6, 2) |> String.to_integer()

      case Date.new(year, month, day) do
        {:ok, date} -> date
        _ -> nil
      end
    rescue
      _ -> nil
    end
  end
  defp parse_allocation_date(_), do: nil
end