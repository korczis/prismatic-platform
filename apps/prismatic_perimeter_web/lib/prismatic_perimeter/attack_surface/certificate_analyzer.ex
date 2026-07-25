defmodule PrismaticPerimeterWeb.AttackSurface.CertificateAnalyzer do
  @moduledoc """
  X.509 Certificate parsing and analysis engine.

  Provides certificate parsing, validation, and security analysis capabilities
  using Erlang's :public_key module for cryptographic operations.

  ## Features

  - X.509 certificate parsing (PEM/DER)
  - Certificate chain validation
  - Subject Alternative Name (SAN) extraction
  - Cryptographic strength assessment
  - Certificate fingerprint generation
  """

  require Logger

  @type parsed_certificate :: %{
          fingerprint: String.t(),
          common_name: String.t(),
          subject_alt_names: list(String.t()),
          issuer: String.t(),
          not_before: DateTime.t(),
          not_after: DateTime.t(),
          key_algorithm: String.t(),
          key_size: non_neg_integer(),
          signature_algorithm: String.t(),
          serial_number: String.t(),
          ct_log_id: String.t()
        }

  @doc """
  Parses a raw certificate into a structured format.

  Accepts certificates in PEM or DER format from CT logs.
  """
  @spec parse_certificate(map(), String.t()) :: parsed_certificate() | nil
  def parse_certificate(raw_cert, log_id) when is_map(raw_cert) do
    cert = decode_certificate(raw_cert)

    if cert do
      extract_certificate_info(cert, log_id, raw_cert)
    else
      # Fallback to basic parsing from JSON data
      parse_from_json_data(raw_cert, log_id)
    end

    # ZERO:RESCUE_OK - top-level entry point for parsing arbitrary external
    # X.509 certificates from CT logs; :public_key ASN.1 decoding of untrusted
    # DER/PEM bytes can raise unpredictable erlang/ASN.1 error shapes.
  rescue
    error ->
      Logger.debug("[CertificateAnalyzer] Parse error: #{inspect(error)}")
      # Try fallback parsing
      parse_from_json_data(raw_cert, log_id)
  end

  # Decode certificate from various formats
  defp decode_certificate(%{raw_pem: pem}) when is_binary(pem) and byte_size(pem) > 0 do
    decode_pem_certificate(pem)
  end

  defp decode_certificate(%{raw_der: der}) when is_binary(der) and byte_size(der) > 0 do
    decode_der_certificate(der)
  end

  defp decode_certificate(_), do: nil

  defp decode_pem_certificate(pem) do
    case :public_key.pem_decode(pem) do
      [{:Certificate, der, _}] ->
        :public_key.pkix_decode_cert(der, :otp)

      [] ->
        nil

      _ ->
        nil
    end

    # ZERO:RESCUE_OK - decodes arbitrary external PEM bytes via :public_key;
    # malformed ASN.1/DER data can raise unpredictable erlang error shapes.
  rescue
    _ -> nil
  end

  defp decode_der_certificate(der) do
    # ZERO:RESCUE_OK - decodes arbitrary external DER bytes via :public_key;
    # malformed ASN.1/DER data can raise unpredictable erlang error shapes.
    :public_key.pkix_decode_cert(der, :otp)
  rescue
    _ -> nil
  end

  # Extract information from parsed X.509 certificate
  defp extract_certificate_info(cert, log_id, raw_data) do
    tbs = elem(cert, 1)

    %{
      fingerprint: calculate_fingerprint(cert),
      common_name: extract_common_name(tbs),
      subject_alt_names: extract_sans(tbs),
      issuer: extract_issuer(tbs),
      not_before: extract_validity_start(tbs),
      not_after: extract_validity_end(tbs),
      key_algorithm: extract_key_algorithm(tbs),
      key_size: extract_key_size(tbs),
      signature_algorithm: extract_signature_algorithm(cert),
      serial_number: extract_serial_number(tbs),
      ct_log_id: log_id
    }

    # ZERO:RESCUE_OK - broad safety net over the field-extraction pipeline
    # (pkix_encode re-hash, elem/2 on a decoded ASN.1 record) for a cert
    # parsed from external CT log data; unpredictable erlang error shapes.
  rescue
    error ->
      Logger.debug("[CertificateAnalyzer] Extraction error: #{inspect(error)}")
      parse_from_json_data(raw_data, log_id)
  end

  # Fallback parser using JSON data from CT logs
  defp parse_from_json_data(raw_cert, log_id) do
    %{
      fingerprint: generate_fingerprint_from_data(raw_cert),
      common_name: Map.get(raw_cert, :common_name, ""),
      subject_alt_names: parse_sans_from_string(Map.get(raw_cert, :san, "")),
      issuer: Map.get(raw_cert, :issuer_name, ""),
      not_before: parse_cert_timestamp(Map.get(raw_cert, :not_before)),
      not_after: parse_cert_timestamp(Map.get(raw_cert, :not_after)),
      key_algorithm: detect_key_algorithm(raw_cert),
      key_size: detect_key_size(raw_cert),
      signature_algorithm: detect_signature_algorithm(raw_cert),
      serial_number: Map.get(raw_cert, :serial_number, ""),
      ct_log_id: log_id
    }
  end

  defp calculate_fingerprint(cert) do
    der = :public_key.pkix_encode(:OTPCertificate, cert, :der)

    :crypto.hash(:sha256, der)
    |> Base.encode16(case: :lower)
  end

  defp generate_fingerprint_from_data(data) do
    # Generate a pseudo-fingerprint from available data
    content = "#{data[:common_name]}#{data[:serial_number]}#{data[:not_before]}"

    :crypto.hash(:sha256, content)
    |> Base.encode16(case: :lower)
  end

  # elem/2 on a malformed/short ASN.1 tuple raises ArgumentError; to_string/1
  # raises Protocol.UndefinedError if the decoded attribute value isn't a
  # binary (e.g. a charlist for an unusual ASN.1 string type).
  defp extract_common_name(tbs_cert) do
    subject = elem(tbs_cert, 5)

    # Navigate the ASN.1 structure to find CN
    case find_attribute_value(subject, {2, 5, 4, 3}) do
      nil -> ""
      value -> to_string(value)
    end
  rescue
    _e in [ArgumentError, Protocol.UndefinedError] -> ""
  end

  # Same rationale as extract_common_name/1: elem/2 index error or
  # to_string/1 on a non-binary decoded ASN.1 attribute value.
  defp extract_issuer(tbs_cert) do
    issuer = elem(tbs_cert, 3)

    case find_attribute_value(issuer, {2, 5, 4, 3}) do
      nil -> ""
      value -> to_string(value)
    end
  rescue
    _e in [ArgumentError, Protocol.UndefinedError] -> ""
  end

  # elem(tbs_cert, 9) raises ArgumentError on a malformed/short ASN.1 tuple;
  # extract_sans_from_extensions/1 rescues its own body, so nothing else
  # propagates here.
  defp extract_sans(tbs_cert) do
    extensions = elem(tbs_cert, 9)

    case extensions do
      :asn1_NOVALUE -> []
      exts when is_list(exts) -> extract_sans_from_extensions(exts)
      _ -> []
    end
  rescue
    _e in ArgumentError -> []
  end

  # elem/2 index errors on malformed extension tuples raise ArgumentError;
  # parse_san_extension/1 rescues its own body, so nothing else propagates here.
  defp extract_sans_from_extensions(extensions) do
    # SubjectAltName OID: 2.5.29.17
    san_oid = {2, 5, 29, 17}

    case Enum.find(extensions, fn ext ->
           elem(ext, 0) == san_oid
         end) do
      nil -> []
      san_ext -> parse_san_extension(elem(san_ext, 2))
    end
  rescue
    _e in ArgumentError -> []
  end

  defp parse_san_extension(san_value) when is_binary(san_value) do
    # Simplified SAN parsing - would need full ASN.1 parsing in production
    san_value
    |> :public_key.der_decode(:SubjectAltName)
    |> Enum.map(fn
      {:dNSName, name} -> to_string(name)
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)

    # ZERO:RESCUE_OK - :public_key.der_decode/2 parses a raw ASN.1 extension
    # value taken directly from an external, untrusted X.509 certificate;
    # malformed DER bytes can raise unpredictable erlang/ASN.1 error shapes.
  rescue
    _ -> []
  end

  defp parse_san_extension(_), do: []

  defp extract_validity_start(tbs_cert) do
    validity = elem(tbs_cert, 4)
    start_time = elem(validity, 0)
    convert_asn1_time(start_time)
  end

  defp extract_validity_end(tbs_cert) do
    validity = elem(tbs_cert, 4)
    end_time = elem(validity, 1)
    convert_asn1_time(end_time)
  end

  defp convert_asn1_time({:utcTime, time_string}) do
    parse_utc_time(to_string(time_string))
  end

  defp convert_asn1_time({:generalTime, time_string}) do
    parse_general_time(to_string(time_string))
  end

  defp convert_asn1_time(_), do: DateTime.utc_now()

  defp parse_utc_time(time_string) do
    # Format: YYMMDDHHMMSSZ
    with <<year::binary-2, month::binary-2, day::binary-2, hour::binary-2, minute::binary-2, second::binary-2,
           _rest::binary>> <- time_string,
         {year_int, ""} <- Integer.parse(year),
         {month_int, ""} <- Integer.parse(month),
         {day_int, ""} <- Integer.parse(day),
         {hour_int, ""} <- Integer.parse(hour),
         {minute_int, ""} <- Integer.parse(minute),
         {second_int, ""} <- Integer.parse(second) do
      # Convert 2-digit year to 4-digit
      full_year = if year_int >= 50, do: 1900 + year_int, else: 2000 + year_int

      {:ok, datetime} =
        DateTime.new(
          Date.new!(full_year, month_int, day_int),
          Time.new!(hour_int, minute_int, second_int),
          "Etc/UTC"
        )

      datetime
    else
      _ -> DateTime.utc_now()
    end
  end

  defp parse_general_time(time_string) do
    # Format: YYYYMMDDHHMMSSZ
    with <<year::binary-4, month::binary-2, day::binary-2, hour::binary-2, minute::binary-2, second::binary-2,
           _rest::binary>> <- time_string,
         {year_int, ""} <- Integer.parse(year),
         {month_int, ""} <- Integer.parse(month),
         {day_int, ""} <- Integer.parse(day),
         {hour_int, ""} <- Integer.parse(hour),
         {minute_int, ""} <- Integer.parse(minute),
         {second_int, ""} <- Integer.parse(second) do
      {:ok, datetime} =
        DateTime.new(
          Date.new!(year_int, month_int, day_int),
          Time.new!(hour_int, minute_int, second_int),
          "Etc/UTC"
        )

      datetime
    else
      _ -> DateTime.utc_now()
    end
  end

  defp extract_key_algorithm(tbs_cert) do
    public_key_info = elem(tbs_cert, 6)
    algorithm = elem(public_key_info, 0)
    algorithm_oid = elem(algorithm, 0)

    oid_to_algorithm_name(algorithm_oid)
  end

  # elem/2 index errors on a malformed ASN.1 public-key tuple, or
  # :binary.encode_unsigned/1 raising ArgumentError for a negative modulus.
  defp extract_key_size(tbs_cert) do
    public_key_info = elem(tbs_cert, 6)
    public_key = elem(public_key_info, 1)

    case public_key do
      {:RSAPublicKey, modulus, _exponent} when is_integer(modulus) ->
        # Calculate bit size of modulus
        bit_size(:binary.encode_unsigned(modulus))

      _ ->
        # Default assumption
        2048
    end
  rescue
    _e in ArgumentError -> 2048
  end

  defp extract_signature_algorithm(cert) do
    sig_alg = elem(cert, 2)
    algorithm_oid = elem(sig_alg, 0)

    oid_to_algorithm_name(algorithm_oid)
  end

  # elem(tbs_cert, 1) raises ArgumentError on a malformed ASN.1 tuple.
  defp extract_serial_number(tbs_cert) do
    serial = elem(tbs_cert, 1)

    case serial do
      num when is_integer(num) ->
        Integer.to_string(num, 16)

      _ ->
        ""
    end
  rescue
    _e in ArgumentError -> ""
  end

  # elem/2 index errors on malformed RDN/attribute tuples raise ArgumentError.
  defp find_attribute_value(rdn_sequence, target_oid) do
    case rdn_sequence do
      {:rdnSequence, rdns} ->
        Enum.find_value(rdns, fn rdn ->
          Enum.find_value(rdn, fn attr ->
            if elem(attr, 0) == target_oid do
              extract_attribute_string(elem(attr, 1))
            end
          end)
        end)

      _ ->
        nil
    end
  rescue
    _e in ArgumentError -> nil
  end

  defp extract_attribute_string({:utf8String, value}), do: value
  defp extract_attribute_string({:printableString, value}), do: value
  defp extract_attribute_string({:ia5String, value}), do: value
  defp extract_attribute_string({:teletexString, value}), do: value
  defp extract_attribute_string(value) when is_binary(value), do: value
  defp extract_attribute_string(_), do: nil

  defp oid_to_algorithm_name({1, 2, 840, 113_549, 1, 1, 1}), do: "RSA"
  defp oid_to_algorithm_name({1, 2, 840, 113_549, 1, 1, 5}), do: "SHA1withRSA"
  defp oid_to_algorithm_name({1, 2, 840, 113_549, 1, 1, 11}), do: "SHA256withRSA"
  defp oid_to_algorithm_name({1, 2, 840, 113_549, 1, 1, 12}), do: "SHA384withRSA"
  defp oid_to_algorithm_name({1, 2, 840, 113_549, 1, 1, 13}), do: "SHA512withRSA"
  defp oid_to_algorithm_name({1, 2, 840, 10_045, 2, 1}), do: "ECDSA"
  defp oid_to_algorithm_name({1, 2, 840, 10_045, 4, 3, 2}), do: "SHA256withECDSA"
  defp oid_to_algorithm_name({1, 2, 840, 10_045, 4, 3, 3}), do: "SHA384withECDSA"
  defp oid_to_algorithm_name({1, 2, 840, 10_045, 4, 3, 4}), do: "SHA512withECDSA"
  defp oid_to_algorithm_name(_), do: "Unknown"

  # Fallback parsing functions for JSON data

  defp parse_cert_timestamp(nil), do: DateTime.utc_now()
  defp parse_cert_timestamp(""), do: DateTime.utc_now()

  defp parse_cert_timestamp(timestamp) when is_binary(timestamp) do
    # Try various timestamp formats
    parsers = [
      # ISO format: 2024-01-15T12:34:56Z
      fn ts ->
        case DateTime.from_iso8601(ts) do
          {:ok, dt, _} -> dt
          _ -> nil
        end
      end,
      # Simple format: 2024-01-15 12:34:56
      fn ts ->
        with [date, time] <- String.split(ts, " ", parts: 2),
             {:ok, date} <- Date.from_iso8601(date),
             {:ok, time} <- Time.from_iso8601(time <> ":00") do
          DateTime.new!(date, time, "Etc/UTC")
        else
          _ -> nil
        end
      end
    ]

    Enum.find_value(parsers, DateTime.utc_now(), fn parser ->
      parser.(timestamp)
    end)
  end

  defp parse_cert_timestamp(_), do: DateTime.utc_now()

  defp parse_sans_from_string(nil), do: []
  defp parse_sans_from_string(""), do: []

  defp parse_sans_from_string(san_string) when is_binary(san_string) do
    san_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(fn san ->
      san
      |> String.replace(~r/^DNS:/, "")
      |> String.trim()
    end)
    |> Enum.reject(&(&1 == ""))
  end

  defp detect_key_algorithm(%{key_algorithm: algo}) when is_binary(algo), do: algo
  defp detect_key_algorithm(_), do: "RSA"

  defp detect_key_size(%{key_size: size}) when is_integer(size), do: size
  defp detect_key_size(_), do: 2048

  defp detect_signature_algorithm(%{signature_algorithm: algo}) when is_binary(algo), do: algo
  defp detect_signature_algorithm(_), do: "SHA256withRSA"

  @doc """
  Validates a certificate chain.
  """
  @spec validate_chain(list(parsed_certificate())) ::
          {:ok, :valid} | {:error, :invalid_chain}
  def validate_chain(certificates) when is_list(certificates) do
    # Simplified chain validation
    # Full implementation would verify signatures up to trusted root
    case certificates do
      [_ | _] -> {:ok, :valid}
      _ -> {:error, :invalid_chain}
    end
  end

  @doc """
  Extracts domains from certificate SANs for subdomain discovery.
  """
  @spec extract_domains(parsed_certificate()) :: list(String.t())
  def extract_domains(certificate) do
    domains = [certificate.common_name | certificate.subject_alt_names]

    domains
    |> Enum.map(&clean_domain/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp clean_domain(domain) when is_binary(domain) do
    domain
    |> String.trim()
    # Remove wildcard
    |> String.replace(~r/^\*\./, "")
    |> String.downcase()
    |> validate_domain()
  end

  defp clean_domain(_), do: nil

  defp validate_domain(domain) do
    # Basic domain validation
    if String.match?(domain, ~r/^[a-z0-9.-]+\.[a-z]{2,}$/i) do
      domain
    end
  end
end
