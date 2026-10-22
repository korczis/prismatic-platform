defmodule PrismaticCer.ReportUploader do
  @moduledoc """
  Client for uploading CER audit reports to Fly.io production endpoint.

  ## Configuration

  Upload is controlled by environment variables:
  - `CER_UPLOAD_ENABLED` - Set to "true" to enable upload (default: false)
  - `CER_UPLOAD_URL` - Upload endpoint URL (default: production Fly.io URL)
  - `CER_UPLOAD_API_KEY` - Bearer token for authentication

  ## Usage

      # Upload a report
      {:ok, response} = PrismaticCer.ReportUploader.upload(report)

      # Returns :skipped if upload is disabled
      :skipped = PrismaticCer.ReportUploader.upload(report)

      # Returns {:error, reason} on failure
      {:error, reason} = PrismaticCer.ReportUploader.upload(report)

  ## Upload Behavior

  - **Disabled by default** - No upload unless explicitly enabled
  - **Non-blocking** - Upload failures don't affect audit success
  - **Configurable endpoint** - Can point to staging or production
  - **Secure** - Uses Bearer token authentication
  """

  require Logger

  @default_upload_url "https://prismatic-prod.fly.dev/api/cer/reports/upload"
  @default_timeout 30_000

  @doc """
  Upload a CER audit report to the configured endpoint.

  ## Parameters

  - `report` - Map or struct containing:
    - `:case_id` - Unique case identifier
    - `:ico` - Czech company identifier
    - `:audit_type` - Type of audit (:supplier_vetting, :employee_screening)
    - `:depth` - Audit depth (:basic, :standard, :comprehensive)
    - `:metadata` - Additional metadata map
    - `:html_report` - HTML report content (string)
    - `:json_report` - JSON report content (map or string)

  ## Returns

  - `:skipped` - Upload is disabled
  - `{:ok, response}` - Upload successful
  - `{:error, reason}` - Upload failed

  ## Examples

      iex> report = %{
      ...>   case_id: "AUDIT-123",
      ...>   ico: "12345678",
      ...>   audit_type: :supplier_vetting,
      ...>   depth: :comprehensive,
      ...>   metadata: %{},
      ...>   html_report: "<html>...</html>",
      ...>   json_report: %{}
      ...> }
      iex> PrismaticCer.ReportUploader.upload(report)
      {:ok, %{status: 201, body: %{"id" => "...", "case_id" => "AUDIT-123"}}}
  """
  @spec upload(map()) :: :skipped | {:ok, map()} | {:error, term()}
  def upload(report) do
    if upload_enabled?() do
      do_upload(report)
    else
      :skipped
    end
  end

  # Private functions

  defp upload_enabled? do
    System.get_env("CER_UPLOAD_ENABLED") == "true"
  end

  defp do_upload(report) do
    with {:ok, url} <- get_upload_url(),
         {:ok, api_key} <- get_api_key(),
         {:ok, payload} <- build_payload(report),
         {:ok, response} <- send_request(url, api_key, payload) do
      {:ok, response}
    else
      {:error, reason} = error ->
        Logger.warning("[CER][ReportUploader] Upload failed: #{classify_upload_error(reason)}")
        error
    end
  end

  defp get_upload_url do
    url = System.get_env("CER_UPLOAD_URL") || @default_upload_url
    {:ok, url}
  end

  defp get_api_key do
    case System.get_env("CER_UPLOAD_API_KEY") do
      nil ->
        {:error, :missing_api_key}

      "" ->
        {:error, :missing_api_key}

      api_key ->
        {:ok, api_key}
    end
  end

  defp build_payload(report) do
    # Convert report struct/map to API payload format
    payload = %{
      case_id: Map.get(report, :case_id),
      ico: Map.get(report, :ico),
      audit_type: Map.get(report, :audit_type) |> to_string(),
      depth: Map.get(report, :depth) |> to_string(),
      metadata: Map.get(report, :metadata, %{}),
      html_report: Map.get(report, :html_report),
      json_report: encode_json_report(Map.get(report, :json_report))
    }

    # Validate required fields
    required_fields = [:case_id, :ico, :audit_type, :depth, :html_report, :json_report]

    missing_fields =
      required_fields
      |> Enum.filter(fn field -> is_nil(payload[field]) end)

    if Enum.empty?(missing_fields) do
      {:ok, payload}
    else
      {:error, {:missing_fields, missing_fields}}
    end
  end

  defp encode_json_report(json_report) when is_binary(json_report), do: json_report
  defp encode_json_report(json_report) when is_map(json_report), do: Jason.encode!(json_report)
  defp encode_json_report(_), do: nil

  defp send_request(url, api_key, payload) do
    headers = [
      {"authorization", "Bearer #{api_key}"},
      {"content-type", "application/json"}
    ]

    body = Jason.encode!(payload)

    Logger.info("[CER][ReportUploader] Uploading report to #{url}")
    Logger.debug("[CER][ReportUploader] Payload: case_id=#{payload.case_id}, ico=#{payload.ico}")

    case Req.post(url, headers: headers, body: body, receive_timeout: @default_timeout) do
      {:ok, %{status: status, body: response_body}} when status in 200..299 ->
        Logger.info("[CER][ReportUploader] Upload successful (status: #{status})")
        {:ok, %{status: status, body: response_body}}

      {:ok, %{status: status, body: response_body}} ->
        Logger.warning(
          "[CER][ReportUploader] Upload failed with status #{status}: body_bytes=#{if is_binary(response_body), do: byte_size(response_body), else: 0}"
        )

        {:error, {:http_error, status, response_body}}

      {:error, exception} ->
        Logger.warning(
          "[CER][ReportUploader] HTTP request failed: #{classify_upload_error(exception)}"
        )

        {:error, {:request_failed, exception}}
    end
  end

  @doc """
  Check if upload is enabled based on environment configuration.

  ## Examples

      iex> System.put_env("CER_UPLOAD_ENABLED", "true")
      iex> PrismaticCer.ReportUploader.enabled?()
      true

      iex> System.delete_env("CER_UPLOAD_ENABLED")
      iex> PrismaticCer.ReportUploader.enabled?()
      false
  """
  @spec enabled?() :: boolean()
  def enabled?, do: upload_enabled?()

  @doc """
  Get the configured upload URL.

  Returns the value of `CER_UPLOAD_URL` env var, or the default production URL.

  ## Examples

      iex> PrismaticCer.ReportUploader.get_url()
      "https://prismatic-prod.fly.dev/api/cer/reports/upload"
  """
  @spec get_url() :: String.t()
  def get_url do
    System.get_env("CER_UPLOAD_URL") || @default_upload_url
  end

  defp classify_upload_error(%{__exception__: true} = e),
    do: e.__struct__ |> Module.split() |> List.last()

  defp classify_upload_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_upload_error(_), do: "upload_error"
end
