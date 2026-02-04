defmodule PrismaticPerimeterWeb.Discovery.Enhanced.CertificateTransparency do
  @moduledoc """
  Certificate Transparency Log integration for Phase 5 enhanced discovery.

  Uses Google CT Log API (crt.sh) to retrieve certificate history for domains.
  Returns comprehensive certificate metadata for security analysis.
  """

  require Logger

  @ct_api_base "https://crt.sh"
  @http_timeout 15_000

  @doc """
  Retrieve Certificate Transparency logs for a domain.

  Returns {:ok, ct_data} with certificate history or {:error, reason}.
  """
  @spec analyze_certificate_transparency(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def analyze_certificate_transparency(domain, opts \\ []) do
    request_id = Keyword.get(opts, :request_id)

    Logger.debug("[CertificateTransparency] Analyzing CT logs for #{domain}",
      request_id: request_id
    )

    case fetch_ct_logs(domain) do
      {:ok, certificates} ->
        ct_data = %{
          domain: domain,
          certificate_count: length(certificates),
          certificates: process_certificates(certificates),
          analyzed_at: DateTime.utc_now(),
          source: "crt.sh"
        }

        Logger.info("[CertificateTransparency] ✅ CT analysis complete for #{domain}: #{length(certificates)} certificates")
        {:ok, ct_data}

      {:error, reason} ->
        Logger.warning("[CertificateTransparency] ❌ CT analysis failed for #{domain}: #{inspect(reason)}")
        {:error, :ct_failed}
    end
  end

  # Private functions

  @spec fetch_ct_logs(String.t()) :: {:ok, [map()]} | {:error, term()}
  defp fetch_ct_logs(domain) do
    url = "#{@ct_api_base}/?q=%.#{domain}&output=json"

    case :httpc.request(:get, {String.to_charlist(url), []},
                       [{:timeout, @http_timeout}, {:autoredirect, false}],
                       [{:body_format, :binary}]) do
      {:ok, {{_version, 200, _reason}, _headers, body}} ->
        case Jason.decode(body) do
          {:ok, certificates} when is_list(certificates) ->
            {:ok, certificates}
          {:ok, _} ->
            {:error, :invalid_json_format}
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

  @spec process_certificates([map()]) :: [map()]
  defp process_certificates(certificates) do
    certificates
    |> Enum.take(50)  # Limit to 50 most recent certificates
    |> Enum.map(&extract_certificate_info/1)
    |> Enum.reject(&is_nil/1)
  end

  @spec extract_certificate_info(map()) :: map() | nil
  defp extract_certificate_info(cert) do
    %{
      id: Map.get(cert, "id"),
      issuer_ca_id: Map.get(cert, "issuer_ca_id"),
      issuer_name: Map.get(cert, "issuer_name"),
      name_value: Map.get(cert, "name_value"),
      min_cert_id: Map.get(cert, "min_cert_id"),
      min_entry_timestamp: parse_ct_timestamp(Map.get(cert, "min_entry_timestamp")),
      not_before: parse_ct_timestamp(Map.get(cert, "not_before")),
      not_after: parse_ct_timestamp(Map.get(cert, "not_after")),
      serial_number: Map.get(cert, "serial_number")
    }
  rescue
    _ -> nil
  end

  @spec parse_ct_timestamp(String.t() | nil) :: DateTime.t() | nil
  defp parse_ct_timestamp(nil), do: nil
  defp parse_ct_timestamp(timestamp_str) when is_binary(timestamp_str) do
    case DateTime.from_iso8601(timestamp_str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end
  defp parse_ct_timestamp(_), do: nil
end