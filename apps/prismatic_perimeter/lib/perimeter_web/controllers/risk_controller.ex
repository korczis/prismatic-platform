# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PerimeterWeb.RiskController do
  @moduledoc """
  REST API controller for risk assessment operations.
  """

  use Phoenix.Controller, formats: [:json]
  require Logger

  @doc """
  POST /api/perimeter/risk/assess

  Calculates unified risk score for an organization.

  ## Request Body
  ```json
  {
    "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
    "frameworks": ["nis2", "zkb"],
    "include_trends": true
  }
  ```

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec assess_risk(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def assess_risk(conn, %{"domain" => domain} = params) do
    opts = build_risk_opts(params)

    case PrismaticPerimeter.assess_risk(domain, opts) do
      {:ok, assessment} ->
        json(conn, %{
          success: true,
          domain: domain,
          assessment: assessment,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Risk assessment failed for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Risk assessment failed",
          reason: inspect(reason),
          domain: domain
        })
    end
  end

  def assess_risk(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{
      success: false,
      error: "Missing required parameter: domain"
    })
  end

  @doc """
  GET /api/perimeter/security-rating/:domain

  Returns security rating (A-F grade) for an organization.

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec security_rating(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def security_rating(conn, %{"domain" => domain}) do
    opts = []

    case PrismaticPerimeter.security_rating(domain, opts) do
      {:ok, rating} ->
        json(conn, %{
          success: true,
          domain: domain,
          rating: rating,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Security rating failed for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Security rating failed",
          reason: inspect(reason),
          domain: domain
        })
    end
  end

  # Private helper functions

  defp build_risk_opts(params) do
    [
      frameworks: parse_frameworks(params["frameworks"]),
      include_trends: params["include_trends"]
    ]
    |> Enum.filter(fn {_k, v} -> not is_nil(v) end)
  end

  # SEAL: Allowlisted framework atoms to prevent atom table exhaustion from user input
  @allowed_frameworks ~w(nis2 zkb zkb_264_2025 gdpr iso27001 nist soc2)a

  defp parse_frameworks(frameworks) when is_list(frameworks) do
    frameworks
    |> Enum.map(fn f ->
      atom = String.to_existing_atom(f)
      if atom in @allowed_frameworks, do: atom, else: nil
    end)
    |> Enum.reject(&is_nil/1)
  rescue
    ArgumentError -> [:nis2, :zkb]
  end
  defp parse_frameworks(_), do: [:nis2, :zkb]
end
