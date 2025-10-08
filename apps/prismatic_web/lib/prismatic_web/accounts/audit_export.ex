defmodule PrismaticWeb.Accounts.AuditExport do
  @moduledoc """
  Audit export utilities.
  """

  @doc """
  Exports audit events to NDJSON.
  """
  def to_ndjson(events) do
    Enum.map_join(events, "\n", &Jason.encode!/1)
  end

  @doc """
  Exports audit events to CSV.
  """
  def to_csv(events) do
    headers = ["id", "actor_id", "action", "subject_type", "subject_id", "meta", "inserted_at"]

    rows =
      Enum.map(events, fn event ->
        [
          event.id,
          event.actor_id,
          event.action,
          event.subject_type,
          event.subject_id,
          Jason.encode!(event.meta),
          event.inserted_at
        ]
      end)

    [headers | rows]
    |> CSV.encode()
    |> Enum.to_list()
    |> Enum.join()
  end

  @doc """
  Redacts PII from meta.
  """
  def redact_pii(meta) do
    meta
    |> Map.update("email", nil, &redact_email/1)
    |> Map.update("ip", nil, &redact_ip/1)
  end

  defp redact_email(email) when is_binary(email) do
    String.replace(email, ~r/(.).+(@.+)/, "\\1***\\2")
  end

  defp redact_email(_), do: nil

  defp redact_ip(ip) when is_binary(ip) do
    String.replace(ip, ~r/\d+\.\d+\.\d+\.(\d+)/, "***.***.***.\\1")
  end

  defp redact_ip(_), do: nil
end
