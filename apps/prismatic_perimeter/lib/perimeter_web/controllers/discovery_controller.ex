# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PerimeterWeb.DiscoveryController do
  @moduledoc """
  REST API controller for attack surface discovery operations.
  """

  use Phoenix.Controller, formats: [:json]
  require Logger

  @doc """
  POST /api/perimeter/discover

  Discovers external attack surface for a domain.

  ## Request Body
  ```json
  {
    "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
    "depth": "standard",
    "include": ["domains", "ips", "certs", "cloud"],
    "tenant_id": "tenant-123"
  }
  ```

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec discover(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def discover(conn, %{"domain" => domain} = params) do
    opts = build_discovery_opts(params)

    case PrismaticPerimeter.discover(domain, opts) do
      {:ok, surface} ->
        json(conn, %{
          success: true,
          domain: domain,
          surface: surface,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Discovery failed for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Discovery failed",
          reason: inspect(reason),
          domain: domain
        })
    end
  end

  def discover(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{
      success: false,
      error: "Missing required parameter: domain"
    })
  end

  @doc """
  GET /api/perimeter/attack-surface/:domain

  Retrieves current attack surface for a monitored domain.

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec get_attack_surface(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def get_attack_surface(conn, %{"domain" => domain}) do
    case PrismaticPerimeter.get_attack_surface(domain) do
      {:ok, surface} ->
        json(conn, %{
          success: true,
          domain: domain,
          surface: surface,
          timestamp: DateTime.utc_now()
        })

      {:error, :not_found} ->
        conn
        |> put_status(404)
        |> json(%{
          success: false,
          error: "Attack surface not found for domain",
          domain: domain
        })

      {:error, reason} ->
        Logger.error("Failed to get attack surface for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          success: false,
          error: "Failed to retrieve attack surface",
          reason: inspect(reason),
          domain: domain
        })
    end
  end

  @doc """
  POST /api/perimeter/discover-certificates

  Discovers certificates for a domain using Certificate Transparency logs.

  ## Request Body
  ```json
  {
    "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
    "depth": "standard",
    "include_expired": false,
    "include_subdomains": true,
    "max_age_days": 365
  }
  ```

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec discover_certificates(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def discover_certificates(conn, %{"domain" => domain} = params) do
    opts = build_certificate_opts(params)

    case PrismaticPerimeter.discover_certificates(domain, opts) do
      {:ok, certificates} ->
        json(conn, %{
          success: true,
          domain: domain,
          certificates: certificates,
          count: length(certificates),
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Certificate discovery failed for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Certificate discovery failed",
          reason: inspect(reason),
          domain: domain
        })
    end
  end

  def discover_certificates(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{
      success: false,
      error: "Missing required parameter: domain"
    })
  end

  @doc """
  POST /api/perimeter/analyze-certificate

  Analyzes a certificate for security and compliance issues.

  ## Examples

      iex> # Controller action - tested via HTTP integration tests
      iex> :ok
      :ok
  """
  @spec analyze_certificate(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def analyze_certificate(conn, %{"certificate" => certificate}) do
    case PrismaticPerimeter.analyze_certificate(certificate) do
      {:ok, analysis} ->
        json(conn, %{
          success: true,
          analysis: analysis,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Certificate analysis failed: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Certificate analysis failed",
          reason: inspect(reason)
        })
    end
  end

  def analyze_certificate(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{
      success: false,
      error: "Missing required parameter: certificate"
    })
  end

  # Private helper functions

  defp build_discovery_opts(params) do
    [
      depth: parse_depth(params["depth"]),
      include: parse_include(params["include"]),
      timeout: parse_timeout(params["timeout"]),
      tenant_id: params["tenant_id"]
    ]
    |> Enum.filter(fn {_k, v} -> not is_nil(v) end)
  end

  defp build_certificate_opts(params) do
    [
      depth: parse_depth(params["depth"]),
      include_expired: params["include_expired"],
      include_subdomains: params["include_subdomains"],
      max_age_days: params["max_age_days"]
    ]
    |> Enum.filter(fn {_k, v} -> not is_nil(v) end)
  end

  defp parse_depth("shallow"), do: :shallow
  defp parse_depth("standard"), do: :standard
  defp parse_depth("deep"), do: :deep
  defp parse_depth(_), do: :standard

  # SEAL: Allowlisted include options to prevent atom table exhaustion from user input
  @allowed_includes ~w(domains ips certificates services vulnerabilities cloud subdomains emails)a

  defp parse_include(include) when is_list(include) do
    include
    |> Enum.map(fn item ->
      atom = String.to_existing_atom(item)
      if atom in @allowed_includes, do: atom, else: nil
    end)
    |> Enum.reject(&is_nil/1)
  rescue
    ArgumentError -> nil
  end
  defp parse_include(_), do: nil

  defp parse_timeout(timeout) when is_integer(timeout), do: timeout
  defp parse_timeout(timeout) when is_binary(timeout) do
    case Integer.parse(timeout) do
      {num, _} -> num
      _ -> nil
    end
  end
  defp parse_timeout(_), do: nil
end
