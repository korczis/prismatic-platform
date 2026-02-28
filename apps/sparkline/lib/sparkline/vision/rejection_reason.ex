defmodule Sparkline.Vision.RejectionReason do
  @moduledoc """
  Standardized rejection reasons for vision analysis failures.

  Provides a consistent enum for categorizing why vision analysis
  was rejected or failed, enabling better debugging and user feedback.
  """

  @type t ::
          :provider_unavailable
          | :api_key_missing
          | :timeout
          | :rate_limit
          | :invalid_image
          | :fetch_failed
          | :resize_failed
          | :resize_timeout
          | :invalid_format
          | :internal_error
          | :provider_config_error
          | :service_unavailable
          | :unknown

  @doc """
  Converts an error message string to a standardized rejection reason atom.

  ## Examples

      iex> RejectionReason.from_error_message("API key not found")
      :api_key_missing

      iex> RejectionReason.from_error_message("Request timed out after 5000ms")
      :timeout

      iex> RejectionReason.from_error_message("Failed to fetch image from URL")
      :fetch_failed
  """
  @spec from_error_message(String.t() | atom()) :: t()
  def from_error_message(message) when is_binary(message) do
    cond do
      String.contains?(message, ["API key", "authentication", "unauthorized"]) ->
        :api_key_missing

      # Specific timeout types must come before general timeout
      String.contains?(message, "resize_timeout") ->
        :resize_timeout

      String.contains?(message, ["timeout", "timed out"]) ->
        :timeout

      String.contains?(message, ["rate limit", "too many requests"]) ->
        :rate_limit

      String.contains?(message, ["fetch", "download", "retrieve"]) ->
        :fetch_failed

      String.contains?(message, ["resize failed", "resize error"]) ->
        :resize_failed

      String.contains?(message, ["invalid image format", "invalid format", "unsupported format"]) ->
        :invalid_format

      String.contains?(message, ["invalid image", "corrupt", "malformed"]) ->
        :invalid_image

      String.contains?(message, ["unavailable", "not available", "service down"]) ->
        :service_unavailable

      String.contains?(message, ["provider", "configuration"]) ->
        :provider_config_error

      true ->
        :internal_error
    end
  end

  # Handle nil explicitly first
  def from_error_message(nil), do: :unknown

  # Handle atom inputs (from preflight rejection)
  def from_error_message(:resize_timeout), do: :resize_timeout
  def from_error_message(:resize_failed), do: :resize_failed
  def from_error_message(:invalid_format), do: :invalid_format
  def from_error_message(:invalid_input), do: :invalid_image
  def from_error_message(atom) when is_atom(atom), do: atom

  # Fallback for other types
  def from_error_message(_), do: :unknown

  @doc """
  Converts a rejection reason to a human-readable message.

  ## Examples

      iex> RejectionReason.to_message(:api_key_missing)
      "Vision API key is not configured"
  """
  @spec to_message(t()) :: String.t()
  def to_message(reason) do
    case reason do
      :provider_unavailable ->
        "Vision provider is currently unavailable"

      :api_key_missing ->
        "Vision API key is not configured"

      :timeout ->
        "Vision analysis timed out"

      :rate_limit ->
        "Vision API rate limit exceeded"

      :invalid_image ->
        "The provided image is invalid or corrupted"

      :fetch_failed ->
        "Failed to fetch the image from the provided URL"

      :resize_failed ->
        "Failed to resize the image for processing"

      :resize_timeout ->
        "Image resize operation timed out"

      :invalid_format ->
        "Unsupported image format"

      :internal_error ->
        "An internal error occurred during vision analysis"

      :provider_config_error ->
        "Vision provider configuration error"

      :service_unavailable ->
        "Vision service is temporarily unavailable"

      :unknown ->
        "An unknown error occurred"
    end
  end

  @doc """
  Determines if the rejection reason indicates a retryable error.

  ## Examples

      iex> RejectionReason.retryable?(:timeout)
      true

      iex> RejectionReason.retryable?(:invalid_image)
      false
  """
  @spec retryable?(t()) :: boolean()
  def retryable?(reason) do
    reason in [:timeout, :rate_limit, :provider_unavailable, :service_unavailable]
  end

  @doc """
  Returns the severity level of the rejection reason.

  ## Levels
  - :critical - Service configuration issues
  - :high - Processing failures
  - :medium - Temporary issues
  - :low - Input issues
  """
  @spec severity(t()) :: :critical | :high | :medium | :low
  def severity(reason) do
    case reason do
      :api_key_missing -> :critical
      :provider_config_error -> :critical
      :internal_error -> :high
      :service_unavailable -> :high
      :provider_unavailable -> :high
      :timeout -> :medium
      :rate_limit -> :medium
      :resize_timeout -> :medium
      :invalid_image -> :low
      :invalid_format -> :low
      :fetch_failed -> :low
      :resize_failed -> :low
      :unknown -> :low
    end
  end
end
