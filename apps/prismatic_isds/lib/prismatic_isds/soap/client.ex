defmodule PrismaticIsds.Soap.Client do
  @moduledoc """
  HTTP transport for ISDS SOAP requests.

  Uses Req with HTTP Basic Auth, proper SOAP headers, and retry logic.
  Handles the ISDS quirk of returning HTTP 200 with HTML on auth failure.
  """

  require Logger

  alias PrismaticIsds.Config
  alias PrismaticIsds.Soap.{Envelope, Parser}

  @soap_content_type "text/xml; charset=utf-8"

  @doc """
  Sends a SOAP request to the specified ISDS endpoint.

  Returns {:ok, parsed_xml} on success or {:error, reason} on failure.
  """
  @spec call(String.t(), String.t(), String.t()) :: {:ok, term()} | {:error, term()}
  def call(url, operation, body_xml) do
    envelope = Envelope.build(operation, body_xml)
    soap_action = "http://isds.czechpoint.cz/v20/#{operation}"

    :telemetry.execute(
      [:prismatic_isds, :request, :start],
      %{system_time: System.system_time()},
      %{operation: operation, url: url}
    )

    start_time = System.monotonic_time(:millisecond)

    result =
      url
      |> build_request(envelope, soap_action)
      |> execute_request(operation)

    duration = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic_isds, :request, :stop],
      %{duration: duration},
      %{operation: operation, url: url, result: result_tag(result)}
    )

    result
  end

  @doc """
  Sends an empty SOAP request (for operations like DummyOperation).
  """
  @spec call_empty(String.t(), String.t()) :: {:ok, term()} | {:error, term()}
  def call_empty(url, operation) do
    envelope = Envelope.build_empty(operation)
    soap_action = "http://isds.czechpoint.cz/v20/#{operation}"

    url
    |> build_request(envelope, soap_action)
    |> execute_request(operation)
  end

  # Private

  defp build_request(url, envelope, soap_action) do
    req =
      Req.new(
        url: url,
        method: :post,
        body: envelope,
        headers: [
          {"content-type", @soap_content_type},
          {"soapaction", soap_action}
        ],
        receive_timeout: Config.timeout(),
        connect_options: connect_options(),
        retry: :transient,
        max_retries: 2,
        retry_delay: fn attempt -> attempt * 1_000 end
      )

    case Config.auth_method() do
      :basic ->
        Req.merge(req, auth: {:basic, "#{Config.username()}:#{Config.password()}"})

      :cert ->
        req

      :cert_basic ->
        Req.merge(req, auth: {:basic, "#{Config.username()}:#{Config.password()}"})
    end
  end

  defp connect_options do
    case Config.auth_method() do
      :basic ->
        []

      auth when auth in [:cert, :cert_basic] ->
        cert_path = Config.cert_path()
        cert_password = Config.cert_password()

        if cert_path do
          transport_opts =
            [certfile: cert_path]
            |> maybe_add_password(cert_password)

          [transport_opts: transport_opts]
        else
          []
        end
    end
  end

  defp maybe_add_password(opts, nil), do: opts
  defp maybe_add_password(opts, password), do: [{:password, String.to_charlist(password)} | opts]

  defp execute_request(req, operation) do
    case Req.request(req) do
      {:ok, %Req.Response{status: 200, body: body}} when is_binary(body) ->
        if html_error_page?(body) do
          Logger.error("ISDS returned HTML error page for #{operation} (likely auth failure)")
          {:error, :authentication_failed}
        else
          Parser.parse_response(body)
        end

      {:ok, %Req.Response{status: 401}} ->
        {:error, :authentication_failed}

      {:ok, %Req.Response{status: 403}} ->
        {:error, :forbidden}

      {:ok, %Req.Response{status: 500, body: body}} when is_binary(body) ->
        Parser.parse_response(body)

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.error("ISDS unexpected response: status=#{status}")
        {:error, {:unexpected_status, status, body}}

      {:error, %Req.TransportError{reason: reason}} ->
        Logger.error("ISDS transport error: #{inspect(reason)}")
        {:error, {:transport_error, reason}}

      {:error, reason} ->
        Logger.error("ISDS request error: #{inspect(reason)}")
        {:error, {:request_error, reason}}
    end
  end

  # ISDS production quirk: returns HTTP 200 with HTML on auth failure
  defp html_error_page?(body) do
    String.contains?(body, "<!DOCTYPE") or String.contains?(body, "<html")
  end

  defp result_tag({:ok, _}), do: :ok
  defp result_tag({:error, _}), do: :error
end
