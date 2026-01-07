defmodule Sparkline.Image.CloudinaryUploader do
  @moduledoc """
  Direct upload of images to Cloudinary using unsigned upload preset.

  ## Configuration

  Required environment variables:
  - `CLOUDINARY_CLOUD_NAME` - Your Cloudinary cloud name
  - `CLOUDINARY_UPLOAD_PRESET` - Unsigned upload preset (create in Cloudinary dashboard)

  OR for signed uploads:
  - `CLOUDINARY_API_KEY` - Your API key
  - `CLOUDINARY_API_SECRET` - Your API secret
  """

  require Logger

  @upload_endpoint "https://api.cloudinary.com/v1_1"
  # 10MB
  @max_file_size 10 * 1024 * 1024

  @doc """
  Upload a file to Cloudinary and get back the public URL.

  ## Parameters
  - `file_path` - Path to the local file to upload
  - `opts` - Options (currently unused, for future expansion)

  ## Returns
  - `{:ok, public_url}` - The Cloudinary URL of the uploaded image
  - `{:error, reason}` - Upload failure reason
  """
  def upload(file_path, _opts \\ []) do
    with {:ok, cloud_name} <- get_cloud_name(),
         {:ok, file_data} <- read_file(file_path),
         {:ok, upload_params} <- build_upload_params(file_data),
         {:ok, response} <- post_to_cloudinary(cloud_name, upload_params) do
      extract_url(response)
    end
  end

  # Private functions

  defp get_cloud_name do
    case System.get_env("CLOUDINARY_CLOUD_NAME") do
      nil -> {:error, :cloudinary_not_configured}
      "" -> {:error, :cloudinary_not_configured}
      name -> {:ok, name}
    end
  end

  defp read_file(file_path) do
    case File.read(file_path) do
      {:ok, data} when byte_size(data) <= @max_file_size ->
        {:ok, data}

      {:ok, _} ->
        {:error, :file_too_large}

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  defp build_upload_params(file_data) do
    # Encode file as base64 data URI
    base64 = Base.encode64(file_data)
    mime_type = detect_mime_type(file_data)
    data_uri = "data:#{mime_type};base64,#{base64}"

    # Check for upload preset (unsigned) or API credentials (signed)
    case get_upload_credentials() do
      {:unsigned, preset} ->
        {:ok,
         %{
           "file" => data_uri,
           "upload_preset" => preset
         }}

      {:signed, api_key, api_secret} ->
        timestamp = System.os_time(:second)
        signature = generate_signature(timestamp, api_secret)

        {:ok,
         %{
           "file" => data_uri,
           "api_key" => api_key,
           "timestamp" => to_string(timestamp),
           "signature" => signature
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_upload_credentials do
    cond do
      # Prefer unsigned upload preset (simpler)
      preset = System.get_env("CLOUDINARY_UPLOAD_PRESET") ->
        {:unsigned, preset}

      # Fall back to signed upload with API credentials
      api_key = System.get_env("CLOUDINARY_API_KEY") ->
        case System.get_env("CLOUDINARY_API_SECRET") do
          nil -> {:error, :cloudinary_api_secret_missing}
          secret -> {:signed, api_key, secret}
        end

      true ->
        {:error, :cloudinary_credentials_missing}
    end
  end

  defp generate_signature(timestamp, api_secret) do
    # Simple signature for basic upload
    # In production, add more parameters as needed
    string_to_sign = "timestamp=#{timestamp}"

    :crypto.mac(:hmac, :sha256, api_secret, string_to_sign)
    |> Base.encode16(case: :lower)
  end

  defp post_to_cloudinary(cloud_name, params) do
    url = "#{@upload_endpoint}/#{cloud_name}/image/upload"

    headers = [
      {"content-type", "application/x-www-form-urlencoded"}
    ]

    # Convert params to form-encoded body
    body = URI.encode_query(params)

    # Use Req or HTTPoison if available, otherwise Finch
    case make_http_request(url, headers, body) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: status, body: body}} ->
        Logger.error("Cloudinary upload failed", status: status, body: body)
        {:error, {:cloudinary_error, status}}

      {:error, reason} ->
        Logger.error("HTTP request failed", error: reason)
        {:error, {:network_error, reason}}
    end
  end

  defp make_http_request(url, headers, body) do
    # Try to use Req if available
    if Code.ensure_loaded?(Req) do
      Req.post(url, headers: headers, body: body)
    else
      # Fall back to Finch
      request = Finch.build(:post, url, headers, body)

      case Finch.request(request, SparklineFinch) do
        {:ok, response} ->
          {:ok, %{status: response.status, body: response.body}}

        error ->
          error
      end
    end
  end

  defp extract_url(%{"secure_url" => url}) when is_binary(url) do
    {:ok, url}
  end

  defp extract_url(%{"url" => url}) when is_binary(url) do
    {:ok, url}
  end

  defp extract_url(response) do
    Logger.error("Invalid Cloudinary response", response: response)
    {:error, :invalid_cloudinary_response}
  end

  defp detect_mime_type(data) do
    # Simple magic byte detection
    case data do
      <<0x89, 0x50, 0x4E, 0x47, _::binary>> -> "image/png"
      <<0xFF, 0xD8, 0xFF, _::binary>> -> "image/jpeg"
      <<0x47, 0x49, 0x46, _::binary>> -> "image/gif"
      <<"RIFF", _::binary-size(4), "WEBP", _::binary>> -> "image/webp"
      _ -> "application/octet-stream"
    end
  end
end
