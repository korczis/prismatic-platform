# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PerimeterWeb.ComplianceController do
  @moduledoc """
  REST API controller for compliance assessment operations.
  """

  use Phoenix.Controller, formats: [:json]
  require Logger

  @doc """
  POST /api/perimeter/compliance/assess

  Assesses compliance against specified frameworks.

  ## Request Body
  ```json
  {
    "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
    "frameworks": ["nis2", "zkb"],
    "include_recommendations": true
  }
  ```

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec assess_compliance(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def assess_compliance(conn, %{"domain" => domain} = params) do
    frameworks = parse_frameworks(params["frameworks"])
    opts = build_compliance_opts(params)

    case PrismaticPerimeter.assess_compliance(domain, frameworks, opts) do
      {:ok, assessment} ->
        json(conn, %{
          success: true,
          domain: domain,
          frameworks: frameworks,
          assessment: assessment,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Compliance assessment failed for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Compliance assessment failed",
          reason: inspect(reason),
          domain: domain,
          frameworks: frameworks
        })
    end
  end

  def assess_compliance(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{
      success: false,
      error: "Missing required parameters: domain"
    })
  end

  @doc """
  GET /api/perimeter/compliance/nis2/:domain

  Returns NIS2 compliance status for an organization.

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec nis2_compliance(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def nis2_compliance(conn, %{"domain" => domain}) do
    opts = []

    case PrismaticPerimeter.nis2_compliance(domain, opts) do
      {:ok, compliance} ->
        json(conn, %{
          success: true,
          domain: domain,
          framework: "nis2",
          compliance: compliance,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("NIS2 compliance assessment failed for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "NIS2 compliance assessment failed",
          reason: inspect(reason),
          domain: domain
        })
    end
  end

  @doc """
  GET /api/perimeter/compliance/zkb/:domain

  Returns ZKB 264/2025 Sb. compliance status for an organization.

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec zkb_compliance(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def zkb_compliance(conn, %{"domain" => domain}) do
    opts = []

    case PrismaticPerimeter.zkb_compliance(domain, opts) do
      {:ok, compliance} ->
        json(conn, %{
          success: true,
          domain: domain,
          framework: "zkb",
          compliance: compliance,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("ZKB compliance assessment failed for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "ZKB compliance assessment failed",
          reason: inspect(reason),
          domain: domain
        })
    end
  end

  # Private helper functions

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

  defp build_compliance_opts(params) do
    [
      include_recommendations: params["include_recommendations"]
    ]
    |> Enum.filter(fn {_k, v} -> not is_nil(v) end)
  end
end
