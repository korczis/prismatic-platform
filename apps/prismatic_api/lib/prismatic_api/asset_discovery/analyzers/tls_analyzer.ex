defmodule PrismaticApi.AssetDiscovery.Analyzers.TlsAnalyzer do
  @moduledoc """
  Real TLS certificate analysis using Erlang's :ssl module.

  Performs synchronous TLS handshake and certificate inspection.
  """

  require Logger

  @doc """
  Performs TLS certificate analysis for a domain.

  Returns a map containing certificate information:
  - subject: Certificate subject DN
  - issuer: Certificate issuer DN
  - serial_number: Certificate serial number
  - not_before: Certificate validity start
  - not_after: Certificate validity end
  - san: Subject Alternative Names
  """
  @spec analyze(String.t()) :: {:ok, map()} | {:error, term()}
  def analyze(domain) when is_binary(domain) do
    domain_charlist = String.to_charlist(domain)
    port = 443

    with {:ok, socket} <- connect_tls(domain_charlist, port),
         {:ok, cert_info} <- extract_certificate_info(socket) do
      :ssl.close(socket)
      {:ok, cert_info}
    else
      {:error, reason} = error ->
        Logger.error("TLS analysis failed for #{domain}: #{inspect(reason)}")
        error
    end
  end

  defp connect_tls(domain, port) do
    options = [
      verify: :verify_none,
      depth: 2,
      cacerts: :public_key.cacerts_get(),
      server_name_indication: domain,
      versions: [:"tlsv1.3", :"tlsv1.2"],
      log_level: :error
    ]

    case :ssl.connect(domain, port, options, 5000) do
      {:ok, socket} ->
        {:ok, socket}

      {:error, :timeout} ->
        {:error, :connection_timeout}

      {:error, reason} ->
        {:error, {:connection_failed, reason}}
    end
  rescue
    e in [RuntimeError, ErlangError, MatchError] ->
      {:error, {:tls_connect_exception, e}}
  end

  defp extract_certificate_info(socket) do
    case :ssl.peercert(socket) do
      {:ok, der_cert} ->
        cert = :public_key.pkix_decode_cert(der_cert, :otp)
        parse_certificate(cert)

      {:error, reason} ->
        {:error, {:peercert_failed, reason}}
    end
  rescue
    e in [RuntimeError, ErlangError, MatchError] ->
      {:error, {:cert_decode_exception, e}}
  end

  defp parse_certificate(cert) do
    try do
      tbs_cert = elem(cert, 1)

      # Extract subject
      subject = extract_dn(elem(tbs_cert, 5))

      # Extract issuer
      issuer = extract_dn(elem(tbs_cert, 3))

      # Extract serial number
      serial_number =
        case elem(tbs_cert, 1) do
          serial when is_integer(serial) ->
            Integer.to_string(serial, 16)

          _ ->
            "unknown"
        end

      # Extract validity
      validity = elem(tbs_cert, 4)
      not_before = extract_time(elem(validity, 0))
      not_after = extract_time(elem(validity, 1))

      # Extract extensions (including SAN)
      extensions = elem(tbs_cert, 7)
      san = extract_san(extensions)

      {:ok,
       %{
         subject: subject,
         issuer: issuer,
         serial_number: serial_number,
         not_before: not_before,
         not_after: not_after,
         san: san,
         discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    rescue
      e in [RuntimeError, ErlangError, MatchError, ArgumentError] ->
        {:error, {:cert_parse_exception, e}}
    end
  end

  defp extract_dn({:rdnSequence, rdn_list}) do
    rdn_list
    |> List.flatten()
    |> Enum.map(fn
      {:AttributeTypeAndValue, oid, value} ->
        {oid_to_name(oid), extract_string(value)}
    end)
    |> Enum.into(%{})
  end

  defp extract_dn(_), do: %{}

  defp oid_to_name({2, 5, 4, 3}), do: :CN
  defp oid_to_name({2, 5, 4, 6}), do: :C
  defp oid_to_name({2, 5, 4, 7}), do: :L
  defp oid_to_name({2, 5, 4, 8}), do: :ST
  defp oid_to_name({2, 5, 4, 10}), do: :O
  defp oid_to_name({2, 5, 4, 11}), do: :OU
  defp oid_to_name(_oid), do: :unknown

  defp extract_string({:utf8String, str}), do: List.to_string(str)
  defp extract_string({:printableString, str}), do: List.to_string(str)
  defp extract_string({:ia5String, str}), do: List.to_string(str)
  defp extract_string(_), do: ""

  defp extract_time({:utcTime, time_str}) do
    parse_utc_time(List.to_string(time_str))
  end

  defp extract_time({:generalizedTime, time_str}) do
    parse_generalized_time(List.to_string(time_str))
  end

  defp extract_time(_), do: nil

  defp parse_utc_time(time_str) do
    # Format: YYMMDDHHMMSSZ
    case time_str do
      <<year::binary-size(2), month::binary-size(2), day::binary-size(2), hour::binary-size(2),
        minute::binary-size(2), second::binary-size(2), "Z">> ->
        year_int = String.to_integer(year)
        full_year = if year_int >= 50, do: 1900 + year_int, else: 2000 + year_int

        {:ok, dt} =
          DateTime.new(
            Date.new!(full_year, String.to_integer(month), String.to_integer(day)),
            Time.new!(
              String.to_integer(hour),
              String.to_integer(minute),
              String.to_integer(second)
            )
          )

        DateTime.to_iso8601(dt)

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  defp parse_generalized_time(time_str) do
    # Format: YYYYMMDDHHMMSSZ
    case time_str do
      <<year::binary-size(4), month::binary-size(2), day::binary-size(2), hour::binary-size(2),
        minute::binary-size(2), second::binary-size(2), "Z">> ->
        {:ok, dt} =
          DateTime.new(
            Date.new!(String.to_integer(year), String.to_integer(month), String.to_integer(day)),
            Time.new!(
              String.to_integer(hour),
              String.to_integer(minute),
              String.to_integer(second)
            )
          )

        DateTime.to_iso8601(dt)

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  defp extract_san(extensions) when is_list(extensions) do
    extensions
    |> Enum.find(fn
      {:Extension, {2, 5, 29, 17}, _, _} -> true
      _ -> false
    end)
    |> case do
      {:Extension, _, _, san_data} ->
        parse_san_data(san_data)

      _ ->
        []
    end
  end

  defp extract_san(_), do: []

  defp parse_san_data(san_data) when is_list(san_data) do
    san_data
    |> Enum.map(fn
      {:dNSName, name} -> List.to_string(name)
      _ -> nil
    end)
    |> Enum.filter(&(&1 != nil))
  end

  defp parse_san_data(_), do: []
end
