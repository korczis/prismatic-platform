defmodule PrismaticPerimeterWeb.Discovery.Enhanced.RDAP do
  @moduledoc """
  RDAP (Registration Data Access Protocol) integration for Phase 5 enhanced discovery.

  Uses RFC 7482 RDAP bootstrap service to query domain registration data.
  Provides comprehensive WHOIS-like information through structured JSON API.
  """

  require Logger

  @rdap_bootstrap_url "https://rdap.org/domain"
  @http_timeout 15_000

  @doc """
  Retrieve RDAP registration data for a domain.

  Returns {:ok, rdap_data} with registration information or {:error, reason}.
  """
  @spec analyze_rdap(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def analyze_rdap(domain, opts \\ []) do
    request_id = Keyword.get(opts, :request_id)

    Logger.debug("[RDAP] Analyzing RDAP for #{domain}",
      request_id: request_id
    )

    case fetch_rdap_data(domain) do
      {:ok, rdap_response} ->
        rdap_data = %{
          domain: domain,
          rdap_response: process_rdap_response(rdap_response),
          analyzed_at: DateTime.utc_now(),
          source: "rdap.org"
        }

        Logger.info("[RDAP] ✅ RDAP analysis complete for #{domain}")
        {:ok, rdap_data}

      {:error, reason} ->
        Logger.warning("[RDAP] ❌ RDAP analysis failed for #{domain}: #{inspect(reason)}")
        {:error, :rdap_failed}
    end
  end

  # Private functions

  @spec fetch_rdap_data(String.t()) :: {:ok, map()} | {:error, term()}
  defp fetch_rdap_data(domain) do
    url = "#{@rdap_bootstrap_url}/#{domain}"

    case :httpc.request(:get, {String.to_charlist(url), []},
                       [{:timeout, @http_timeout}, {:autoredirect, true}],
                       [{:body_format, :binary}]) do
      {:ok, {{_version, 200, _reason}, _headers, body}} ->
        case Jason.decode(body) do
          {:ok, rdap_response} ->
            {:ok, rdap_response}
          {:error, _} ->
            {:error, :json_decode_failed}
        end

      {:ok, {{_version, status, _reason}, _headers, _body}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    exception ->
      {:error, exception}
  end

  @spec process_rdap_response(map()) :: map()
  defp process_rdap_response(rdap_response) do
    %{
      object_class_name: Map.get(rdap_response, "objectClassName"),
      handle: Map.get(rdap_response, "handle"),
      ldh_name: Map.get(rdap_response, "ldhName"),
      unicode_name: Map.get(rdap_response, "unicodeName"),
      status: Map.get(rdap_response, "status", []),
      events: extract_events(Map.get(rdap_response, "events", [])),
      nameservers: extract_nameservers(Map.get(rdap_response, "nameservers", [])),
      entities: extract_entities(Map.get(rdap_response, "entities", []))
    }
  end

  @spec extract_events([map()]) :: [map()]
  defp extract_events(events) when is_list(events) do
    Enum.map(events, fn event ->
      %{
        event_action: Map.get(event, "eventAction"),
        event_date: parse_rdap_date(Map.get(event, "eventDate"))
      }
    end)
  end
  defp extract_events(_), do: []

  @spec extract_nameservers([map()]) :: [String.t()]
  defp extract_nameservers(nameservers) when is_list(nameservers) do
    Enum.map(nameservers, fn ns ->
      Map.get(ns, "ldhName", "")
    end)
    |> Enum.reject(&(&1 == ""))
  end
  defp extract_nameservers(_), do: []

  @spec extract_entities([map()]) :: [map()]
  defp extract_entities(entities) when is_list(entities) do
    Enum.map(entities, fn entity ->
      %{
        object_class_name: Map.get(entity, "objectClassName"),
        handle: Map.get(entity, "handle"),
        roles: Map.get(entity, "roles", []),
        v_card_array: extract_vcard_info(Map.get(entity, "vcardArray"))
      }
    end)
  end
  defp extract_entities(_), do: []

  @spec extract_vcard_info(list() | nil) :: map()
  defp extract_vcard_info([_version, properties]) when is_list(properties) do
    Enum.reduce(properties, %{}, fn
      [property_name, _params, _type, value], acc when is_binary(property_name) and is_binary(value) ->
        Map.put(acc, String.downcase(property_name), value)
      _, acc ->
        acc
    end)
  rescue
    _ -> %{}
  end
  defp extract_vcard_info(_), do: %{}

  @spec parse_rdap_date(String.t() | nil) :: DateTime.t() | nil
  defp parse_rdap_date(nil), do: nil
  defp parse_rdap_date(date_str) when is_binary(date_str) do
    case DateTime.from_iso8601(date_str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end
  defp parse_rdap_date(_), do: nil
end