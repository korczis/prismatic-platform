defmodule PrismaticIsds.Config do
  @moduledoc """
  Runtime configuration for the ISDS SOAP client.

  Reads credentials and endpoint configuration from application environment,
  which is populated from OS environment variables via runtime.exs.
  """

  @prod_base_url "https://ws1.mojedatovaschranka.cz"
  @test_base_url "https://ws1.czebox.cz"
  @prod_cert_url "https://ws1c.mojedatovaschranka.cz"
  @test_cert_url "https://ws1c.czebox.cz"

  @spec username() :: String.t() | nil
  def username, do: get(:username) || System.get_env("ISDS_USERNAME")

  @spec password() :: String.t() | nil
  def password, do: get(:password) || System.get_env("ISDS_PASSWORD")

  @spec databox_id() :: String.t() | nil
  def databox_id, do: get(:databox_id) || System.get_env("ISDS_DATABOX_ID")

  @spec environment() :: :test | :production
  def environment do
    case get(:environment) || System.get_env("ISDS_ENVIRONMENT", "test") do
      env when env in [:production, "production", "prod"] -> :production
      _ -> :test
    end
  end

  @spec auth_method() :: :basic | :cert | :cert_basic
  def auth_method do
    case get(:auth_method) || System.get_env("ISDS_AUTH_METHOD", "basic") do
      method when method in [:cert, "cert"] -> :cert
      method when method in [:cert_basic, "cert_basic"] -> :cert_basic
      _ -> :basic
    end
  end

  @spec base_url() :: String.t()
  def base_url do
    case get(:base_url) || System.get_env("ISDS_BASE_URL") do
      url when is_binary(url) and url != "" -> url
      _ -> default_base_url()
    end
  end

  @spec timeout() :: pos_integer()
  def timeout do
    case get(:timeout) do
      t when is_integer(t) and t > 0 -> t
      _ -> 30_000
    end
  end

  @spec cert_path() :: String.t() | nil
  def cert_path, do: get(:cert_path) || System.get_env("ISDS_CERT_PATH")

  @spec cert_password() :: String.t() | nil
  def cert_password, do: get(:cert_password) || System.get_env("ISDS_CERT_PASSWORD")

  @spec configured?() :: boolean()
  def configured? do
    case auth_method() do
      :basic -> username() != nil and password() != nil
      :cert -> cert_path() != nil
      :cert_basic -> username() != nil and password() != nil and cert_path() != nil
    end
  end

  # Endpoint paths
  @spec operations_url() :: String.t()
  def operations_url, do: base_url() <> endpoint_prefix() <> "/DS/dz"

  @spec info_url() :: String.t()
  def info_url, do: base_url() <> endpoint_prefix() <> "/DS/dx"

  @spec search_url() :: String.t()
  def search_url, do: base_url() <> endpoint_prefix() <> "/DS/df"

  @spec account_url() :: String.t()
  def account_url, do: base_url() <> endpoint_prefix() <> "/DS/DsManage"

  # Private

  defp default_base_url do
    case {environment(), auth_method()} do
      {:production, :basic} -> @prod_base_url
      {:production, _cert} -> @prod_cert_url
      {:test, :basic} -> @test_base_url
      {:test, _cert} -> @test_cert_url
    end
  end

  defp endpoint_prefix do
    case auth_method() do
      :basic -> ""
      :cert -> "/cert"
      :cert_basic -> "/certds"
    end
  end

  defp get(key) do
    Application.get_env(:prismatic_isds, key)
  end
end
