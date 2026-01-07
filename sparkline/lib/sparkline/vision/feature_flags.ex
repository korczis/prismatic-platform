defmodule Sparkline.Vision.FeatureFlags do
  @moduledoc """
  Feature flags for gradual vision analysis rollout.

  Provides runtime configuration for enabling/disabling vision analysis features
  and controlling their behavior in production environments.

  ## Usage

      if FeatureFlags.enabled?() do
        # Execute vision analysis
        Vision.analyze(image)
      end

      # Get current provider
      provider = FeatureFlags.provider()

      # Check cost limits
      if cost <= FeatureFlags.max_cost() do
        # Proceed with analysis
      end
  """

  require Logger

  @doc """
  Check if vision analysis is enabled.

  Controlled by the VISION_ANALYSIS_ENABLED environment variable.
  Default: false (disabled for safety)
  """
  @spec enabled? :: boolean()
  def enabled? do
    Application.get_env(:sparkline, [Sparkline.Vision, :enabled], false)
  end

  @doc """
  Get the default vision provider.

  ENFORCEMENT: ALWAYS returns :anthropic per security policy.
  NO other providers allowed.
  """
  @spec provider :: atom()
  def provider do
    # ENFORCEMENT: Anthropic Claude Vision ONLY
    # Ignore all configuration and always return :anthropic
    Logger.debug(
      "Vision provider ENFORCED to :anthropic (ONLY supported provider via FeatureFlags)"
    )

    :anthropic
  end

  @doc """
  Get maximum cost per analysis in USD.

  Returns a Decimal for precise cost calculation.
  Default: $0.30 USD
  """
  @spec max_cost :: Decimal.t()
  def max_cost do
    Application.get_env(
      :sparkline,
      [Sparkline.Vision, :max_cost_per_analysis],
      Decimal.new("0.30")
    )
  end

  @doc """
  Get maximum analyses allowed per hour.

  Used for rate limiting to prevent abuse.
  Default: 100 analyses per hour
  """
  @spec max_analyses_per_hour :: integer()
  def max_analyses_per_hour do
    Application.get_env(:sparkline, [Sparkline.Vision, :max_analyses_per_hour], 100)
  end

  @doc """
  Get maximum concurrent analyses allowed.

  Prevents overwhelming the API providers.
  Default: 5 concurrent analyses
  """
  @spec max_concurrent_analyses :: integer()
  def max_concurrent_analyses do
    Application.get_env(:sparkline, [Sparkline.Vision, :max_concurrent_analyses], 5)
  end

  @doc """
  Get daily cost limit in USD.

  Hard stop to prevent excessive charges.
  Default: $100.00 USD per day
  """
  @spec daily_cost_limit :: Decimal.t()
  def daily_cost_limit do
    Application.get_env(:sparkline, [Sparkline.Vision, :daily_cost_limit], Decimal.new("100.00"))
  end

  @doc """
  Get the cost percentage at which to trigger alerts.

  When daily spend reaches this percentage of the limit, alerts are triggered.
  Default: 0.80 (80%)
  """
  @spec alert_at_cost_percentage :: float()
  def alert_at_cost_percentage do
    Application.get_env(:sparkline, [Sparkline.Vision, :alert_at_cost_percentage], 0.80)
  end

  @doc """
  Get OCR confidence threshold.

  Minimum confidence level for OCR results to be considered valid.
  Default: 0.70 (70%)
  """
  @spec ocr_confidence_threshold :: float()
  def ocr_confidence_threshold do
    Application.get_env(:sparkline, [Sparkline.Vision, :ocr_confidence_threshold], 0.70)
  end

  @doc """
  Get truth laundering detection threshold.

  Critical gap threshold for detecting potential truth laundering.
  Default: 0.50 (50% gap)
  """
  @spec truth_laundering_threshold :: float()
  def truth_laundering_threshold do
    Application.get_env(:sparkline, [Sparkline.Vision, :truth_laundering_critical_gap], 0.50)
  end

  @doc """
  Get OpenAI API configuration.

  Returns a keyword list with API key, model, and max tokens.
  """
  @spec openai_config :: keyword()
  def openai_config do
    [
      api_key: Application.get_env(:sparkline, [Sparkline.Vision, :openai_api_key]),
      model:
        Application.get_env(:sparkline, [Sparkline.Vision, :openai_model], "gpt-4-vision-preview"),
      max_tokens: Application.get_env(:sparkline, [Sparkline.Vision, :openai_max_tokens], 1000)
    ]
  end

  @doc """
  Get Anthropic API configuration.

  Returns a keyword list with API key, model, and max tokens.
  """
  @spec anthropic_config :: keyword()
  def anthropic_config do
    [
      api_key: Application.get_env(:sparkline, [Sparkline.Vision, :anthropic_api_key]),
      model:
        Application.get_env(
          :sparkline,
          [Sparkline.Vision, :anthropic_model],
          "claude-3-haiku-20240307"
        ),
      max_tokens: Application.get_env(:sparkline, [Sparkline.Vision, :anthropic_max_tokens], 1000)
    ]
  end

  @doc """
  Get Tesseract OCR configuration.

  Returns a keyword list with path and language settings.
  """
  @spec tesseract_config :: keyword()
  def tesseract_config do
    [
      path:
        Application.get_env(:sparkline, [Sparkline.Vision, :tesseract_path], "/usr/bin/tesseract"),
      lang: Application.get_env(:sparkline, [Sparkline.Vision, :tesseract_lang], "eng")
    ]
  end

  @doc """
  Check if a specific feature is enabled with percentage rollout.

  Used for gradual feature rollout to percentage of users.

  ## Examples

      # Check if vision is enabled for this user (10% rollout)
      if FeatureFlags.enabled_for_user?(user_id, 10) do
        # Enable vision features
      end
  """
  @spec enabled_for_user?(String.t(), integer()) :: boolean()
  def enabled_for_user?(user_id, percentage) when percentage >= 0 and percentage <= 100 do
    # Only check if main feature is enabled
    if enabled?() do
      # Use consistent hashing for stable rollout
      hash = :erlang.phash2(user_id, 100)
      hash < percentage
    else
      false
    end
  end

  @doc """
  Get complete feature flag status.

  Returns a map with all current feature flag values.
  Useful for debugging and monitoring.
  """
  @spec status :: map()
  def status do
    %{
      enabled: enabled?(),
      provider: provider(),
      max_cost: max_cost(),
      max_analyses_per_hour: max_analyses_per_hour(),
      max_concurrent_analyses: max_concurrent_analyses(),
      daily_cost_limit: daily_cost_limit(),
      alert_percentage: alert_at_cost_percentage(),
      ocr_confidence_threshold: ocr_confidence_threshold(),
      truth_laundering_threshold: truth_laundering_threshold()
    }
  end
end
