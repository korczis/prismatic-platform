defmodule AppAiDrift.Test.MockRepo do
  @moduledoc """
  Mock Repo module for testing EventStore error handling.

  Enables testing different exception scenarios to validate
  the distinction between database failures and programming errors.

  Test mode is controlled by Application.get_env(:app_ai_drift, :test_error_mode).
  """

  # Check test error mode from Application environment
  def all(_query) do
    case Application.get_env(:app_ai_drift, :test_error_mode) do
      :db_error ->
        raise Postgrex.Error, message: "connection refused"

      :internal_error ->
        raise ArgumentError, message: "invalid query parameter"

      :transaction_error ->
        raise Postgrex.Error, message: "transaction error"

      _ ->
        []
    end
  end

  def one(_query) do
    case Application.get_env(:app_ai_drift, :test_error_mode) do
      :db_error ->
        raise DBConnection.ConnectionError, message: "database unavailable"

      :internal_error ->
        raise RuntimeError, message: "unexpected internal error"

      :transaction_error ->
        raise Postgrex.Error, message: "transaction rollback"

      _ ->
        nil
    end
  end
end
