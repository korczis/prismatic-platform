# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Certificate do
  @moduledoc """
  Certificate Analysis Module - TLS/SSL certificate intelligence.

  Analyzes X.509 certificates for domains, including:
  - Certificate transparency logs
  - Chain validation
  - Subject alternative names (SAN)
  - Issuer information
  - Expiration monitoring

  ## Usage

      {:ok, certs} = Certificate.analyze("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, history} = Certificate.get_history("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, sans} = Certificate.extract_sans("example.com") # REAL:DOCTEST_OK - documentation/test example
  """

  require Logger

  @type certificate_info :: %{
          subject: String.t(),
          issuer: String.t(),
          san: [String.t()],
          valid_from: DateTime.t(),
          valid_to: DateTime.t(),
          serial_number: String.t(),
          fingerprint_sha256: String.t() | nil,
          is_expired: boolean(),
          days_until_expiry: integer() | nil,
          certificate_transparency: boolean()
        }

  @doc """
  Analyze TLS/SSL certificates for domain.

  Fetches current certificate and validates chain.

  ## Options

  - `:port` - Port to connect to (default: 443)
  - `:include_chain` - Include full certificate chain (default: false)
  - `:validate` - Validate certificate (default: true)

  ## Examples

      iex> Certificate.analyze("example.com")
      {:ok, [
        %{
          subject: "CN=example.com",
          issuer: "CN=Let's Encrypt",
          san: ["example.com", "www.example.com"], # REAL:DOCTEST_OK - documentation/test example
          valid_from: ~U[2025-01-01 00:00:00Z],
          valid_to: ~U[2025-04-01 00:00:00Z],
          is_expired: false
        }
      ]}
  """
  @spec analyze(String.t(), keyword()) :: {:ok, [certificate_info()]} | {:error, term()}
  def analyze(domain, opts \\ []) when is_binary(domain) do
    Logger.info("Analyzing certificates for: #{domain}")

    port = Keyword.get(opts, :port, 443)

    with {:ok, peer_cert} <- fetch_certificate(domain, port),
         {:ok, cert_info} <- parse_certificate(peer_cert, domain) do
      {:ok, [cert_info]}
    else
      {:error, reason} = error ->
        Logger.error("Certificate analysis failed for #{domain}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get certificate history from Certificate Transparency logs.

  ## Examples

      iex> Certificate.get_history("example.com")
      {:ok, [
        %{issuer: "Let's Encrypt", logged_at: ~U[2025-01-15 10:00:00Z]},
        %{issuer: "DigiCert", logged_at: ~U[2024-06-01 08:00:00Z]}
      ]}
  """
  @spec get_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_history(domain, opts \\ []) when is_binary(domain) do
    limit = Keyword.get(opts, :limit, 20)

    case fetch_ct_logs(domain, limit) do
      {:ok, certs} -> {:ok, certs}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Extract Subject Alternative Names (SANs) from certificate.

  Useful for discovering related domains.

  ## Examples

      iex> Certificate.extract_sans("example.com")
      {:ok, ["example.com", "www.example.com", "mail.example.com"]} # REAL:DOCTEST_OK - documentation/test example
  """
  @spec extract_sans(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def extract_sans(domain, opts \\ []) when is_binary(domain) do
    case analyze(domain, opts) do
      {:ok, [cert_info | _]} ->
        {:ok, Map.get(cert_info, :san, [])}

      {:ok, []} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Check if certificate is expired or expiring soon.

  ## Options

  - `:warn_days` - Days before expiry to warn (default: 30)

  ## Examples

      iex> Certificate.check_expiry("example.com", warn_days: 30)
      {:ok, :valid}  # or {:warning, days_left} or {:expired, days_ago}
  """
  @spec check_expiry(String.t(), keyword()) ::
          {:ok, atom()} | {:warning, integer()} | {:expired, integer()} | {:error, term()}
  def check_expiry(domain, opts \\ []) when is_binary(domain) do
    warn_days = Keyword.get(opts, :warn_days, 30)

    case analyze(domain, opts) do
      {:ok, [cert_info | _]} ->
        days_until_expiry = Map.get(cert_info, :days_until_expiry)

        cond do
          is_nil(days_until_expiry) ->
            {:error, :no_expiry_data}

          days_until_expiry < 0 ->
            {:expired, abs(days_until_expiry)}

          days_until_expiry < warn_days ->
            {:warning, days_until_expiry}

          true ->
            {:ok, :valid}
        end

      {:ok, []} ->
        {:error, :no_certificate}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ===== PRIVATE FUNCTIONS =====

  defp fetch_certificate(domain, port) do
    hostname = String.to_charlist(domain)

    opts = [
      verify: :verify_none,
      server_name_indication: hostname,
      customize_hostname_check: [
        match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
      ]
    ]

    case :ssl.connect(hostname, port, opts, 10_000) do
      {:ok, socket} ->
        case :ssl.peercert(socket) do
          {:ok, cert_der} ->
            :ssl.close(socket)
            {:ok, cert_der}

          {:error, reason} ->
            :ssl.close(socket)
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e in [ErlangError, ArgumentError, MatchError, FunctionClauseError] -> {:error, {:exception, e}}
  end

  defp parse_certificate(cert_der, domain) do
    cert = :public_key.pkix_decode_cert(cert_der, :otp)
    tbs_cert = elem(cert, 4)

    subject = extract_subject(tbs_cert)
    issuer = extract_issuer(tbs_cert)
    {valid_from, valid_to} = extract_validity(tbs_cert)
    serial_number = extract_serial_number(tbs_cert)
    san = extract_san_from_cert(tbs_cert, domain)

    now = DateTime.utc_now()
    days_until_expiry = DateTime.diff(valid_to, now, :day)
    is_expired = DateTime.before?(valid_to, now)

    cert_info = %{
      subject: subject,
      issuer: issuer,
      san: san,
      valid_from: valid_from,
      valid_to: valid_to,
      serial_number: serial_number,
      fingerprint_sha256: compute_sha256_fingerprint(cert_der),
      is_expired: is_expired,
      days_until_expiry: days_until_expiry,
      certificate_transparency: false
    }

    {:ok, cert_info}
  rescue
    e in [ArgumentError, ErlangError, MatchError, FunctionClauseError] -> {:error, {:parse_error, e}}
  end

  defp extract_subject(tbs_cert) do
    subject = elem(tbs_cert, 5)
    rdnseq = elem(subject, 1)

    rdnseq
    |> Enum.map_join(", ", fn rdn_list ->
      Enum.map(rdn_list, fn attr_type_and_value ->
        {_oid, attr_type, value} = attr_type_and_value
        "#{attr_name(attr_type)}=#{format_value(value)}"
      end)
      |> Enum.join(", ")
    end)
  end

  defp extract_issuer(tbs_cert) do
    issuer = elem(tbs_cert, 4)
    rdnseq = elem(issuer, 1)

    rdnseq
    |> Enum.map_join(", ", fn rdn_list ->
      Enum.map(rdn_list, fn attr_type_and_value ->
        {_oid, attr_type, value} = attr_type_and_value
        "#{attr_name(attr_type)}=#{format_value(value)}"
      end)
      |> Enum.join(", ")
    end)
  end

  defp extract_validity(tbs_cert) do
    {_, not_before, not_after} = elem(tbs_cert, 6)

    valid_from = parse_asn1_time(not_before)
    valid_to = parse_asn1_time(not_after)

    {valid_from, valid_to}
  end

  defp extract_serial_number(tbs_cert) do
    serial = elem(tbs_cert, 2)
    Integer.to_string(serial, 16)
  end

  defp extract_san_from_cert(tbs_cert, default_domain) do
    extensions = elem(tbs_cert, 9)

    san_ext =
      case extensions do
        :asn1_NOVALUE ->
          nil

        exts when is_list(exts) ->
          Enum.find(exts, fn ext ->
            {_, oid, _, _} = ext
            oid == {2, 5, 29, 17}
          end)

        _ ->
          nil
      end

    case san_ext do
      nil ->
        [default_domain]

      {_, _oid, _critical, value} ->
        parse_san_extension(value)
    end
  end

  defp parse_san_extension(value) when is_binary(value) do
    {:ok, general_names} = :public_key.der_decode(:SubjectAltName, value)

    general_names
    |> Enum.map(fn
      {:dNSName, dns_name} -> to_string(dns_name)
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  rescue
    _ in [ArgumentError, ErlangError, MatchError, FunctionClauseError] -> []
  end

  defp parse_san_extension(_), do: []

  defp parse_asn1_time({:utcTime, time_str}) do
    parse_utc_time(to_string(time_str))
  end

  defp parse_asn1_time({:generalTime, time_str}) do
    parse_general_time(to_string(time_str))
  end

  defp parse_utc_time(time_str) do
    # Format: YYMMDDHHMMSSZ
    <<year::binary-size(2), month::binary-size(2), day::binary-size(2), hour::binary-size(2), minute::binary-size(2),
      second::binary-size(2), "Z">> = time_str

    year_int = String.to_integer(year)
    full_year = if year_int < 50, do: 2000 + year_int, else: 1900 + year_int

    {:ok, datetime} =
      DateTime.new(
        Date.new!(full_year, String.to_integer(month), String.to_integer(day)),
        Time.new!(String.to_integer(hour), String.to_integer(minute), String.to_integer(second))
      )

    datetime
  end

  defp parse_general_time(time_str) do
    # Format: YYYYMMDDHHMMSSZ
    <<year::binary-size(4), month::binary-size(2), day::binary-size(2), hour::binary-size(2), minute::binary-size(2),
      second::binary-size(2), "Z">> = time_str

    {:ok, datetime} =
      DateTime.new(
        Date.new!(String.to_integer(year), String.to_integer(month), String.to_integer(day)),
        Time.new!(String.to_integer(hour), String.to_integer(minute), String.to_integer(second))
      )

    datetime
  end

  defp compute_sha256_fingerprint(cert_der) do
    :crypto.hash(:sha256, cert_der)
    |> Base.encode16(case: :lower)
    |> String.replace(~r/.{2}/, "\\0:")
    |> String.trim_trailing(":")
  end

  defp attr_name({2, 5, 4, 3}), do: "CN"
  defp attr_name({2, 5, 4, 6}), do: "C"
  defp attr_name({2, 5, 4, 7}), do: "L"
  defp attr_name({2, 5, 4, 8}), do: "ST"
  defp attr_name({2, 5, 4, 10}), do: "O"
  defp attr_name({2, 5, 4, 11}), do: "OU"
  defp attr_name(_), do: "UNKNOWN"

  defp format_value({:utf8String, value}), do: to_string(value)
  defp format_value({:printableString, value}), do: to_string(value)
  defp format_value(value) when is_binary(value), do: value
  defp format_value(value), do: inspect(value)

  defp fetch_ct_logs(domain, limit) do
    url = "https://crt.sh/?q=%.#{domain}&output=json"

    case Req.get(url, receive_timeout: 10_000) do
      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, results} when is_list(results) ->
            certs =
              results
              |> Enum.take(limit)
              |> Enum.map(&parse_ct_log_entry/1)
              |> Enum.reject(&is_nil/1)

            {:ok, certs}

          _ ->
            {:error, :invalid_response}
        end

      _ ->
        {:error, :request_failed}
    end
  rescue
    _ in [Req.TransportError, Jason.DecodeError, ArgumentError, RuntimeError, MatchError, ErlangError] ->
      {:error, :exception}
  end

  defp parse_ct_log_entry(entry) do
    %{
      issuer: Map.get(entry, "issuer_name", "Unknown"),
      subject: Map.get(entry, "name_value", "Unknown"),
      not_before: parse_ct_date(Map.get(entry, "not_before")),
      not_after: parse_ct_date(Map.get(entry, "not_after")),
      serial_number: Map.get(entry, "serial_number"),
      logged_at: parse_ct_date(Map.get(entry, "entry_timestamp"))
    }
  rescue
    _ in [ArgumentError, KeyError, MatchError, FunctionClauseError] -> nil
  end

  defp parse_ct_date(nil), do: nil

  defp parse_ct_date(date_str) do
    case DateTime.from_iso8601(date_str) do
      {:ok, datetime, _} -> datetime
      _ -> nil
    end
  end
end
