defmodule Prismatic.Observability.Defaults do
  @moduledoc """
  Canonical metadata key list and shared constants.

  Single source of truth — every formatter, backend, and configuration
  should reference these lists so adding a new key in one place
  propagates everywhere uniformly.
  """

  @metadata_keys [
    :request_id,
    :trace_id,
    :span_id,
    :user_id,
    :session_id,
    :case_id,
    :entity_id,
    :tool,
    :app,
    :subsystem,
    :module,
    :function,
    :line,
    :file,
    :pid,
    :node,
    :registered_name,
    :initial_call,
    :crash_reason,
    :duration_ms,
    :transport,
    :view,
    :live_view,
    :websocket_state,
    :source,
    :correlation_id
  ]

  @redacted_keys [
    :password,
    :passwd,
    :secret,
    :api_key,
    :apikey,
    :authorization,
    :auth_token,
    :access_token,
    :refresh_token,
    :session_token,
    :cookie,
    :anthropic_api_key,
    :openai_api_key,
    :stripe_secret,
    :credit_card,
    :ssn
  ]

  @doc "Canonical metadata key list — feed this into every Logger backend."
  @spec metadata_keys() :: [atom()]
  def metadata_keys, do: @metadata_keys

  @doc "Atoms whose metadata value must be redacted in log output."
  @spec redacted_keys() :: [atom()]
  def redacted_keys, do: @redacted_keys

  @doc "Returns true if `key` is on the redacted list."
  @spec redact?(atom()) :: boolean()
  def redact?(key) when is_atom(key), do: key in @redacted_keys
  def redact?(_), do: false
end
