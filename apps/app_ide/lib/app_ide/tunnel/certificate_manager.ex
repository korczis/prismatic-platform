defmodule AppIde.Tunnel.CertificateManager do
  @moduledoc """
  TLS certificate management for secure tunnel connections.

  Handles certificate lifecycle including:
  - Self-signed certificate generation for development
  - Certificate validation and expiry checking
  - Certificate metadata extraction
  - Certificate rotation notifications

  ## Security Notes

  Self-signed certificates are suitable for development and internal use.
  Production deployments should use certificates from a trusted CA
  (e.g., Let's Encrypt via Cloudflare Tunnel, or a corporate CA).
  """

  require Logger

  @type cert_info :: %{
          subject: String.t(),
          issuer: String.t(),
          not_before: DateTime.t(),
          not_after: DateTime.t(),
          serial: String.t(),
          fingerprint_sha256: String.t(),
          self_signed: boolean()
        }

  @type cert_status :: :valid | :expiring_soon | :expired | :not_found | :invalid

  @default_cert_dir "priv/certs"
  @expiry_warning_days 30

  @doc """
  Generates a self-signed certificate pair for development use.

  Creates both a certificate and private key at the specified paths.
  Uses OpenSSL via System.cmd for certificate generation.

  Returns `{:ok, %{cert_path: path, key_path: path}}` or `{:error, reason}`.

  ## Options

    * `:cert_path` - Output path for the certificate. Default: `priv/certs/dev.pem`
    * `:key_path` - Output path for the private key. Default: `priv/certs/dev.key`
    * `:common_name` - CN for the certificate. Default: `"localhost"`
    * `:days` - Validity period in days. Default: `365`
    * `:key_size` - RSA key size in bits. Default: `4096`

  """
  @spec generate_self_signed(keyword()) :: {:ok, map()} | {:error, String.t()}
  def generate_self_signed(opts \\ []) do
    cert_dir = Application.get_env(:app_ide, :cert_dir, @default_cert_dir)
    cert_path = Keyword.get(opts, :cert_path, Path.join(cert_dir, "dev.pem"))
    key_path = Keyword.get(opts, :key_path, Path.join(cert_dir, "dev.key"))
    common_name = Keyword.get(opts, :common_name, "localhost")
    days = Keyword.get(opts, :days, 365)
    key_size = Keyword.get(opts, :key_size, 4096)

    with :ok <- ensure_directory(cert_path),
         :ok <- ensure_directory(key_path),
         :ok <- check_openssl_available(),
         {:ok, _output} <- run_openssl_genrsa(key_path, key_size),
         {:ok, _output} <- run_openssl_req(cert_path, key_path, common_name, days) do
      # Set restrictive permissions on private key
      File.chmod(key_path, 0o600)

      Logger.info(
        "[CertificateManager] Generated self-signed certificate: CN=#{common_name}, " <>
          "valid for #{days} days"
      )

      {:ok, %{cert_path: cert_path, key_path: key_path}}
    end
  end

  @doc """
  Checks the status of a certificate file.

  Returns the certificate status:
  - `:valid` - Certificate exists and is valid
  - `:expiring_soon` - Certificate expires within #{@expiry_warning_days} days
  - `:expired` - Certificate has expired
  - `:not_found` - Certificate file does not exist
  - `:invalid` - Certificate file exists but cannot be parsed
  """
  @spec check_status(String.t()) :: cert_status()
  def check_status(cert_path) when is_binary(cert_path) do
    case File.exists?(cert_path) do
      false ->
        :not_found

      true ->
        case get_expiry_date(cert_path) do
          {:ok, expiry} ->
            now = DateTime.utc_now()
            warning_threshold = DateTime.add(now, @expiry_warning_days * 86_400, :second)

            cond do
              DateTime.compare(expiry, now) == :lt -> :expired
              DateTime.compare(expiry, warning_threshold) == :lt -> :expiring_soon
              true -> :valid
            end

          {:error, _reason} ->
            :invalid
        end
    end
  end

  @doc """
  Extracts metadata from a certificate file.

  Returns certificate information including subject, issuer, validity dates,
  and fingerprint.
  """
  @spec get_info(String.t()) :: {:ok, cert_info()} | {:error, String.t()}
  def get_info(cert_path) when is_binary(cert_path) do
    with {:file_exists, true} <- {:file_exists, File.exists?(cert_path)},
         {:ok, subject} <- extract_field(cert_path, "subject"),
         {:ok, issuer} <- extract_field(cert_path, "issuer"),
         {:ok, not_before_str} <- extract_field(cert_path, "startdate"),
         {:ok, not_after_str} <- extract_field(cert_path, "enddate"),
         {:ok, serial} <- extract_field(cert_path, "serial"),
         {:ok, fingerprint} <- extract_fingerprint(cert_path) do
      info = %{
        subject: String.trim(subject),
        issuer: String.trim(issuer),
        not_before: parse_openssl_date(not_before_str),
        not_after: parse_openssl_date(not_after_str),
        serial: String.trim(serial),
        fingerprint_sha256: String.trim(fingerprint),
        self_signed: String.trim(subject) == String.trim(issuer)
      }

      {:ok, info}
    else
      {:file_exists, false} ->
        {:error, "Certificate file not found: #{cert_path}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Validates that a certificate and key pair match.

  Compares the modulus of the certificate and private key to ensure
  they correspond to each other.
  """
  @spec validate_pair(String.t(), String.t()) :: :ok | {:error, String.t()}
  def validate_pair(cert_path, key_path) do
    with {:cert_exists, true} <- {:cert_exists, File.exists?(cert_path)},
         {:key_exists, true} <- {:key_exists, File.exists?(key_path)},
         {:ok, cert_modulus} <- get_cert_modulus(cert_path),
         {:ok, key_modulus} <- get_key_modulus(key_path) do
      if String.trim(cert_modulus) == String.trim(key_modulus) do
        :ok
      else
        {:error, "Certificate and key do not match"}
      end
    else
      {:cert_exists, false} -> {:error, "Certificate not found: #{cert_path}"}
      {:key_exists, false} -> {:error, "Key not found: #{key_path}"}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Returns the number of days until a certificate expires.

  Returns `{:ok, days}` where days can be negative if already expired,
  or `{:error, reason}`.
  """
  @spec days_until_expiry(String.t()) :: {:ok, integer()} | {:error, String.t()}
  def days_until_expiry(cert_path) do
    case get_expiry_date(cert_path) do
      {:ok, expiry} ->
        now = DateTime.utc_now()
        diff_seconds = DateTime.diff(expiry, now, :second)
        {:ok, div(diff_seconds, 86_400)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private helpers

  @spec ensure_directory(String.t()) :: :ok | {:error, String.t()}
  defp ensure_directory(file_path) do
    dir = Path.dirname(file_path)

    case File.mkdir_p(dir) do
      :ok -> :ok
      {:error, reason} -> {:error, "Failed to create directory #{dir}: #{reason}"}
    end
  end

  @spec check_openssl_available() :: :ok | {:error, String.t()}
  defp check_openssl_available do
    case System.find_executable("openssl") do
      nil -> {:error, "openssl is not installed or not in PATH"}
      _path -> :ok
    end
  end

  @spec run_openssl_genrsa(String.t(), pos_integer()) :: {:ok, String.t()} | {:error, String.t()}
  defp run_openssl_genrsa(key_path, key_size) do
    case System.cmd("openssl", ["genrsa", "-out", key_path, to_string(key_size)],
           stderr_to_stdout: true
         ) do
      {output, 0} -> {:ok, output}
      {output, code} -> {:error, "openssl genrsa failed (exit #{code}): #{output}"}
    end
  end

  @spec run_openssl_req(String.t(), String.t(), String.t(), pos_integer()) ::
          {:ok, String.t()} | {:error, String.t()}
  defp run_openssl_req(cert_path, key_path, common_name, days) do
    args = [
      "req",
      "-new",
      "-x509",
      "-key",
      key_path,
      "-out",
      cert_path,
      "-days",
      to_string(days),
      "-subj",
      "/CN=#{common_name}/O=AppIde/OU=Development",
      "-addext",
      "subjectAltName=DNS:#{common_name},DNS:*.#{common_name},IP:127.0.0.1"
    ]

    case System.cmd("openssl", args, stderr_to_stdout: true) do
      {output, 0} -> {:ok, output}
      {output, code} -> {:error, "openssl req failed (exit #{code}): #{output}"}
    end
  end

  @spec get_expiry_date(String.t()) :: {:ok, DateTime.t()} | {:error, String.t()}
  defp get_expiry_date(cert_path) do
    case extract_field(cert_path, "enddate") do
      {:ok, date_str} -> {:ok, parse_openssl_date(date_str)}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec extract_field(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  defp extract_field(cert_path, field) do
    case System.cmd(
           "openssl",
           ["x509", "-in", cert_path, "-noout", "-#{field}"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        # Remove the field name prefix (e.g., "subject=", "issuer=")
        value =
          output
          |> String.trim()
          |> String.split("=", parts: 2)
          |> List.last()
          |> String.trim()

        {:ok, value}

      {output, _code} ->
        {:error, "Failed to extract #{field}: #{output}"}
    end
  end

  @spec extract_fingerprint(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  defp extract_fingerprint(cert_path) do
    case System.cmd(
           "openssl",
           ["x509", "-in", cert_path, "-noout", "-fingerprint", "-sha256"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        fingerprint =
          output
          |> String.trim()
          |> String.split("=", parts: 2)
          |> List.last()
          |> String.trim()

        {:ok, fingerprint}

      {output, _code} ->
        {:error, "Failed to extract fingerprint: #{output}"}
    end
  end

  @spec get_cert_modulus(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  defp get_cert_modulus(cert_path) do
    case System.cmd(
           "openssl",
           ["x509", "-in", cert_path, "-noout", "-modulus"],
           stderr_to_stdout: true
         ) do
      {output, 0} -> {:ok, output}
      {output, _code} -> {:error, "Failed to get cert modulus: #{output}"}
    end
  end

  @spec get_key_modulus(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  defp get_key_modulus(key_path) do
    case System.cmd(
           "openssl",
           ["rsa", "-in", key_path, "-noout", "-modulus"],
           stderr_to_stdout: true
         ) do
      {output, 0} -> {:ok, output}
      {output, _code} -> {:error, "Failed to get key modulus: #{output}"}
    end
  end

  @spec parse_openssl_date(String.t()) :: DateTime.t()
  defp parse_openssl_date(date_str) do
    # OpenSSL dates look like: "Feb 11 12:00:00 2027 GMT"
    # Fallback to current time if parsing fails
    date_str = String.trim(date_str)

    case DateTime.from_iso8601(date_str) do
      {:ok, dt, _offset} ->
        dt

      {:error, _} ->
        # Try parsing OpenSSL notAfter format
        case parse_openssl_date_manual(date_str) do
          {:ok, dt} -> dt
          {:error, _} -> DateTime.utc_now()
        end
    end
  end

  @spec parse_openssl_date_manual(String.t()) :: {:ok, DateTime.t()} | {:error, :invalid_format}
  defp parse_openssl_date_manual(date_str) do
    months = %{
      "Jan" => 1,
      "Feb" => 2,
      "Mar" => 3,
      "Apr" => 4,
      "May" => 5,
      "Jun" => 6,
      "Jul" => 7,
      "Aug" => 8,
      "Sep" => 9,
      "Oct" => 10,
      "Nov" => 11,
      "Dec" => 12
    }

    # Format: "Mon DD HH:MM:SS YYYY GMT" or "MonDD HH:MM:SS YYYY GMT"
    case Regex.run(
           ~r/(\w{3})\s+(\d{1,2})\s+(\d{2}):(\d{2}):(\d{2})\s+(\d{4})/,
           date_str
         ) do
      [_, month_str, day, hour, minute, second, year] ->
        month = Map.get(months, month_str, 1)

        case NaiveDateTime.new(
               String.to_integer(year),
               month,
               String.to_integer(day),
               String.to_integer(hour),
               String.to_integer(minute),
               String.to_integer(second)
             ) do
          {:ok, ndt} -> {:ok, DateTime.from_naive!(ndt, "Etc/UTC")}
          {:error, _} -> {:error, :invalid_format}
        end

      _ ->
        {:error, :invalid_format}
    end
  end
end
