defmodule PrismaticDd.Validators.IcoValidator do
  @moduledoc """
  Czech IČO (Identifikační Číslo Osoby) validation using mod-11 weighted checksum
  and optional ARES REST API lookup.

  Ported from REDACTED-ai-transformation/src/agents/ares_validator.py.

  ## Algorithm

  IČO must be exactly 8 digits. Weights [8,7,6,5,4,3,2] are applied to the
  first 7 digits. The 8th digit is a check digit derived from `weighted_sum % 11`:

  - remainder == 0 → check digit = 1
  - remainder == 1 → structurally invalid (11-1=10, not a single digit)
  - otherwise → check digit = 11 - remainder

  ## Examples

      iex> PrismaticDd.Validators.IcoValidator.valid_checksum?("27074358")
      true

      iex> PrismaticDd.Validators.IcoValidator.valid_checksum?("12345678")
      false

      iex> PrismaticDd.Validators.IcoValidator.valid_checksum?("abc")
      false
  """

  require Logger

  @weights [8, 7, 6, 5, 4, 3, 2]
  @ares_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/"

  @doc """
  Validate Czech IČO using mod-11 weighted checksum.

  Returns `true` if the IČO has valid format and checksum, `false` otherwise.

  ## Examples

      iex> PrismaticDd.Validators.IcoValidator.valid_checksum?("27074358")
      true

      iex> PrismaticDd.Validators.IcoValidator.valid_checksum?("00000000")
      false

      iex> PrismaticDd.Validators.IcoValidator.valid_checksum?(nil)
      false
  """
  @spec valid_checksum?(String.t() | nil) :: boolean()
  def valid_checksum?(nil), do: false

  def valid_checksum?(ico) when is_binary(ico) do
    with true <- byte_size(ico) == 8,
         true <- String.match?(ico, ~r/^\d{8}$/),
         digits <- ico |> String.graphemes() |> Enum.map(&String.to_integer/1),
         weighted_sum <- digits |> Enum.take(7) |> Enum.zip(@weights) |> Enum.reduce(0, fn {d, w}, acc -> acc + d * w end),
         remainder <- rem(weighted_sum, 11),
         {:ok, expected} <- check_digit(remainder) do
      Enum.at(digits, 7) == expected
    else
      _ -> false
    end
  end

  def valid_checksum?(_), do: false

  @doc """
  Validate IČO and return a structured result.

  Returns `{:ok, ico}` for valid IČOs, `{:error, reason}` for invalid ones.

  ## Examples

      iex> PrismaticDd.Validators.IcoValidator.validate("27074358")
      {:ok, "27074358"}

      iex> PrismaticDd.Validators.IcoValidator.validate("123")
      {:error, :invalid_format}
  """
  @spec validate(String.t() | nil) :: {:ok, String.t()} | {:error, atom()}
  def validate(nil), do: {:error, :nil_input}

  def validate(ico) when is_binary(ico) do
    ico = String.trim(ico)

    cond do
      byte_size(ico) != 8 -> {:error, :invalid_length}
      not String.match?(ico, ~r/^\d{8}$/) -> {:error, :invalid_format}
      not valid_checksum?(ico) -> {:error, :invalid_checksum}
      true -> {:ok, ico}
    end
  end

  def validate(_), do: {:error, :invalid_type}

  @doc """
  Look up company data from the Czech ARES REST API.

  Returns `{:ok, data}` on success or `{:error, reason}` on failure.
  Validates checksum before making the API call.

  ## Options

  - `:timeout` - HTTP timeout in milliseconds (default: 10_000)

  ## Examples

      PrismaticDd.Validators.IcoValidator.lookup_ares("27074358")
      # => {:ok, %{"obchodniJmeno" => "...", ...}}
  """
  @spec lookup_ares(String.t(), keyword()) :: {:ok, map()} | {:error, atom() | String.t()}
  def lookup_ares(ico, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 10_000)

    case validate(ico) do
      {:error, reason} ->
        Logger.warning("ARES lookup skipped — invalid IČO: #{ico} (#{reason})")
        {:error, reason}

      {:ok, ico} ->
        url = @ares_url <> ico

        case make_ares_request(url, timeout) do
          {:ok, %{status: 200, body: body}} ->
            case Jason.decode(body) do
              {:ok, data} -> {:ok, data}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: status}} ->
            {:error, "HTTP #{status}"}

          {:error, reason} ->
            Logger.error("ARES request error for IČO #{ico}: #{inspect(reason)}")
            {:error, :request_failed}
        end
    end
  end

  @doc """
  Validate an IČO and enrich with ARES data. Returns a finding map.

  ## Examples

      PrismaticDd.Validators.IcoValidator.validate_with_ares("27074358", "Firma s.r.o.")
      # => {:ok, %{ico: "27074358", ares_name: "...", status: :active}}
  """
  @spec validate_with_ares(String.t(), String.t(), keyword()) ::
          {:ok, map()} | {:error, map()}
  def validate_with_ares(ico, entity_name, opts \\ []) do
    case validate(ico) do
      {:error, reason} ->
        {:error, %{
          ico: ico,
          entity_name: entity_name,
          issue: :invalid_checksum,
          severity: :critical,
          detail: "IČO #{ico} has invalid checksum (#{reason})"
        }}

      {:ok, ico} ->
        case lookup_ares(ico, opts) do
          {:error, :not_found} ->
            {:error, %{
              ico: ico,
              entity_name: entity_name,
              issue: :not_found_in_ares,
              severity: :high,
              detail: "IČO #{ico} not found in ARES registry"
            }}

          {:error, reason} ->
            {:error, %{
              ico: ico,
              entity_name: entity_name,
              issue: :ares_lookup_failed,
              severity: :medium,
              detail: "ARES lookup failed: #{inspect(reason)}"
            }}

          {:ok, ares_data} ->
            findings = analyze_ares_data(ico, entity_name, ares_data)

            case findings do
              [] ->
                {:ok, %{
                  ico: ico,
                  entity_name: entity_name,
                  ares_name: extract_name(ares_data),
                  status: :active,
                  findings: []
                }}

              findings ->
                max_severity = findings |> Enum.map(& &1.severity) |> max_severity()

                {:error, %{
                  ico: ico,
                  entity_name: entity_name,
                  ares_name: extract_name(ares_data),
                  status: if(dissolved?(ares_data), do: :dissolved, else: :active),
                  findings: findings,
                  severity: max_severity
                }}
            end
        end
    end
  end

  # Private helpers

  defp check_digit(0), do: {:ok, 1}
  defp check_digit(1), do: :error
  defp check_digit(remainder) when remainder in 2..10, do: {:ok, 11 - remainder}
  defp check_digit(_), do: :error

  defp make_ares_request(url, timeout) do
    case Finch.build(:get, url, [{"accept", "application/json"}])
         |> Finch.request(PrismaticFinch, receive_timeout: timeout) do
      {:ok, %Finch.Response{status: status, body: body}} ->
        {:ok, %{status: status, body: body}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp extract_name(ares_data) do
    Map.get(ares_data, "obchodniJmeno") || Map.get(ares_data, "nazev")
  end

  defp dissolved?(ares_data) do
    cond do
      Map.has_key?(ares_data, "datumZaniku") and ares_data["datumZaniku"] != nil -> true
      is_binary(ares_data["stavSubjektu"]) and String.contains?(String.upcase(ares_data["stavSubjektu"]), "ZANIK") -> true
      true -> false
    end
  end

  defp analyze_ares_data(ico, entity_name, ares_data) do
    findings = []

    findings =
      if dissolved?(ares_data) do
        zanik = Map.get(ares_data, "datumZaniku", "unknown date")
        [%{
          issue: :company_dissolved,
          severity: :critical,
          field: "ico_company_status",
          value_a: "active",
          value_b: "dissolved (#{zanik})",
          detail: "Entity '#{entity_name}' IČO #{ico} is dissolved in ARES"
        } | findings]
      else
        findings
      end

    findings =
      case extract_name(ares_data) do
        nil ->
          findings

        ares_name ->
          if String.downcase(String.trim(entity_name)) != String.downcase(String.trim(ares_name)) do
            [%{
              issue: :name_mismatch,
              severity: :high,
              field: "ico_name_mismatch",
              value_a: entity_name,
              value_b: ares_name,
              detail: "Name mismatch: registry='#{entity_name}' vs ARES='#{ares_name}'"
            } | findings]
          else
            findings
          end
      end

    Enum.reverse(findings)
  end

  defp max_severity(severities) do
    priority = %{critical: 0, high: 1, medium: 2, low: 3}
    Enum.min_by(severities, &Map.get(priority, &1, 99))
  end
end
