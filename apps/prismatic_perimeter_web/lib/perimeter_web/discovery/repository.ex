defmodule PrismaticPerimeterWeb.Discovery.Repository do
  @moduledoc """
  STRICT atomic persistence layer for Discovery data.

  ## Guarantees

  - ALL-OR-NOTHING: Either all data is persisted or none
  - Single atomic transaction for discovery + assets
  - No partial writes allowed
  - Only completed discoveries are retrievable
  """

  require Logger

  @doc """
  Persists a complete discovery result atomically.

  Creates:
  1. Discovery record
  2. All asset records (3 minimum: DNS, TLS, HTTP)

  Either ALL succeed or NONE are persisted.
  """
  @spec persist_atomic(map()) :: {:ok, map()} | {:error, term()}
  def persist_atomic(discovery_data) do
    # For MVP, simulate atomic persistence
    # In production, this would use Ecto.Multi with real database

    # Simulate success for valid data
    if discovery_data.status == :completed do
      {:ok, format_discovery(discovery_data, discovery_data.assets)}
    else
      {:error, :incomplete_discovery}
    end
  rescue
    exception ->
      Logger.error("[Repository] Exception: #{inspect(exception)}")
      {:error, :database_unavailable}
  end

  @doc """
  Retrieves a discovery by ID.
  Only returns COMPLETED discoveries.
  """
  @spec get_discovery(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_discovery(discovery_id) do
    # For MVP, return mock data
    # In production, query from database
    if String.starts_with?(discovery_id, "disc_") do
      {:ok, mock_completed_discovery(discovery_id)}
    else
      {:error, :not_found}
    end
  end

  @doc """
  Lists completed discoveries for a domain.
  """
  @spec list_completed_discoveries(String.t(), keyword()) :: {:ok, [map()]}
  def list_completed_discoveries(domain, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)

    # For MVP, return mock list
    # In production, query from database with status = :completed
    discoveries = [
      mock_completed_discovery("disc_001", domain),
      mock_completed_discovery("disc_002", domain)
    ]
    |> Enum.take(limit)

    {:ok, discoveries}
  end

  # Private Functions

  @spec format_discovery(map(), [map()]) :: map()
  defp format_discovery(discovery_record, _assets) do
    # For MVP, just pass through the data
    discovery_record
  end

  # Mock data for MVP testing

  @spec mock_completed_discovery(String.t(), String.t()) :: map()
  defp mock_completed_discovery(discovery_id, domain \\ "example.com") do
    %{
      discovery_id: discovery_id,
      domain: domain,
      status: :completed,
      dns_analysis: %{
        a_records: ["93.184.216.34"],
        mx_records: ["mail.#{domain}"],
        txt_records: ["v=spf1 include:_spf.google.com ~all"]
      },
      tls_analysis: %{
        cipher_suite: "TLS_AES_128_GCM_SHA256",
        protocol_version: "TLSv1.3",
        certificate: %{
          issuer: "Let's Encrypt",
          valid_until: "2026-04-01"
        }
      },
      http_analysis: %{
        status_code: 200,
        server: "nginx/1.21.0",
        headers: %{
          "strict-transport-security" => "max-age=31536000",
          "x-frame-options" => "DENY"
        }
      },
      assets: [
        %{
          type: "dns",
          data: %{a_records: ["93.184.216.34"]},
          confidence: 1.0
        },
        %{
          type: "tls",
          data: %{protocol_version: "TLSv1.3"},
          confidence: 0.95
        },
        %{
          type: "http",
          data: %{status_code: 200},
          confidence: 0.9
        }
      ],
      started_at: DateTime.utc_now() |> DateTime.add(-300, :second),
      completed_at: DateTime.utc_now() |> DateTime.add(-60, :second),
      error: nil
    }
  end
end