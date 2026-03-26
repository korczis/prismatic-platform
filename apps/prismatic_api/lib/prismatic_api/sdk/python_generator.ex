defmodule PrismaticApi.SDK.PythonGenerator do
  @moduledoc """
  Python SDK generator for the Prismatic API.

  Generates a fully typed Python client SDK with Pydantic models,
  async support, and comprehensive error handling.

  ## Features

  - **Type Hints**: Full Python 3.10+ type annotations
  - **Pydantic Models**: Request/response validation with Pydantic v2
  - **Async Support**: Both sync and async client implementations
  - **Modern Python**: Uses httpx for HTTP, dataclasses for simple types
  - **CLI Support**: Optional CLI wrapper using Typer

  ## Generated Structure

  ```
  prismatic_api_client/
  |-- prismatic_api/
  |   |-- __init__.py
  |   |-- client.py         # Main client class
  |   |-- models.py         # Pydantic models
  |   |-- endpoints/
  |   |   |-- __init__.py
  |   |   |-- storage.py
  |   |   `-- ...
  |   |-- errors.py
  |   `-- utils.py
  |-- pyproject.toml
  |-- README.md
  `-- tests/
  ```
  """

  alias PrismaticApi.Discovery.Registry

  @type generation_options :: %{
          package_name: String.t(),
          version: String.t(),
          output_dir: String.t(),
          include_async: boolean(),
          include_cli: boolean()
        }

  @default_options %{
    package_name: "prismatic-api-client",
    version: "1.0.0",
    output_dir: "generated/python",
    include_async: true,
    include_cli: false
  }

  # Public API

  @doc """
  Generates a complete Python SDK.
  """
  @spec generate(generation_options()) :: {:ok, map()} | {:error, term()}
  def generate(options \\ %{}) do
    opts = Map.merge(@default_options, options)
    endpoints = Registry.all_endpoints()
    by_module = Enum.group_by(endpoints, & &1.app_name)

    files = %{
      "prismatic_api/__init__.py" => generate_init(by_module),
      "prismatic_api/client.py" => generate_client(opts),
      "prismatic_api/models.py" => generate_models(endpoints),
      "prismatic_api/errors.py" => generate_errors(),
      "prismatic_api/utils.py" => generate_utils(),
      "prismatic_api/endpoints/__init__.py" => generate_endpoints_init(by_module),
      "pyproject.toml" => generate_pyproject(opts),
      "README.md" => generate_readme(opts)
    }

    # Generate per-module endpoint files
    module_files =
      for {module_name, module_endpoints} <- by_module, into: %{} do
        {"prismatic_api/endpoints/#{module_name}.py",
         generate_module_endpoints(module_name, module_endpoints)}
      end

    all_files = Map.merge(files, module_files)

    {:ok, all_files}
  end

  @doc """
  Writes generated SDK files to disk.
  """
  @spec write_to_disk(map(), String.t()) :: :ok | {:error, term()}
  def write_to_disk(files, base_path) do
    Enum.each(files, fn {file_path, content} ->
      full_path = Path.join(base_path, file_path)
      dir = Path.dirname(full_path)
      File.mkdir_p!(dir)
      File.write!(full_path, content)
    end)

    :ok
  rescue
    error in [RuntimeError, ArgumentError, File.Error] -> {:error, error}
  end

  # Private Functions - Init Generation

  defp generate_init(by_module) do
    module_imports =
      by_module
      |> Map.keys()
      |> Enum.sort()
      |> Enum.map(fn name -> "from prismatic_api.endpoints import #{name}" end)
      |> Enum.join("\n")

    """
    \"\"\"
    Prismatic API Python Client

    Auto-generated from OpenAPI specification
    Generated at: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    \"\"\"

    from prismatic_api.client import PrismaticClient, AsyncPrismaticClient
    from prismatic_api.errors import (
        PrismaticError,
        ApiError,
        ValidationError,
        NetworkError,
        AuthenticationError,
        RateLimitError,
    )
    from prismatic_api.models import *

    #{module_imports}

    __version__ = "1.0.0"
    __all__ = [
        "PrismaticClient",
        "AsyncPrismaticClient",
        "PrismaticError",
        "ApiError",
        "ValidationError",
        "NetworkError",
        "AuthenticationError",
        "RateLimitError",
    ]
    """
  end

  defp generate_endpoints_init(by_module) do
    imports =
      by_module
      |> Map.keys()
      |> Enum.sort()
      |> Enum.map(fn name ->
        "from prismatic_api.endpoints.#{name} import #{to_class_name(name)}Endpoints"
      end)
      |> Enum.join("\n")

    exports =
      by_module
      |> Map.keys()
      |> Enum.sort()
      |> Enum.map(fn name -> "    \"#{to_class_name(name)}Endpoints\"," end)
      |> Enum.join("\n")

    """
    \"\"\"
    Endpoint modules for Prismatic API
    \"\"\"

    #{imports}

    __all__ = [
    #{exports}
    ]
    """
  end

  # Private Functions - Client Generation

  defp generate_client(opts) do
    async_client =
      if opts.include_async do
        generate_async_client()
      else
        ""
      end

    """
    \"\"\"
    Prismatic API Client

    Main client class for interacting with the Prismatic API.
    \"\"\"

    from __future__ import annotations

    import httpx
    from typing import Any, TypeVar, Generic, overload
    from dataclasses import dataclass, field
    from urllib.parse import urljoin

    from prismatic_api.errors import (
        ApiError,
        ValidationError,
        NetworkError,
        AuthenticationError,
        RateLimitError,
    )

    T = TypeVar("T")

    @dataclass
    class ClientConfig:
        \"\"\"Configuration for the Prismatic API client.\"\"\"

        base_url: str = "http://localhost:4004"
        api_key: str | None = None
        timeout: float = 30.0
        headers: dict[str, str] = field(default_factory=dict)
        debug: bool = False

    class PrismaticClient:
        \"\"\"
        Synchronous client for the Prismatic API.

        Example:
            >>> client = PrismaticClient(api_key="prism_xxx")
            >>> health = client.get("/api/v1/health")
        \"\"\"

        def __init__(
            self,
            base_url: str = "http://localhost:4004",
            api_key: str | None = None,
            timeout: float = 30.0,
            headers: dict[str, str] | None = None,
            debug: bool = False,
        ) -> None:
            self.config = ClientConfig(
                base_url=base_url,
                api_key=api_key,
                timeout=timeout,
                headers=headers or {},
                debug=debug,
            )
            self._client = httpx.Client(
                base_url=base_url,
                timeout=timeout,
                headers=self._build_headers(),
            )

        def __enter__(self) -> PrismaticClient:
            return self

        def __exit__(self, *args: Any) -> None:
            self.close()

        def close(self) -> None:
            \"\"\"Close the HTTP client.\"\"\"
            self._client.close()

        def set_api_key(self, api_key: str) -> None:
            \"\"\"Set the API key.\"\"\"
            self.config.api_key = api_key
            self._client.headers["Authorization"] = f"Bearer {api_key}"

        def request(
            self,
            method: str,
            path: str,
            *,
            params: dict[str, Any] | None = None,
            json: dict[str, Any] | None = None,
            headers: dict[str, str] | None = None,
        ) -> Any:
            \"\"\"Make an API request.\"\"\"
            url = path if path.startswith("http") else path

            if self.config.debug:
                print(f"[Prismatic] {method} {url}")

            try:
                response = self._client.request(
                    method,
                    url,
                    params=params,
                    json=json,
                    headers=headers,
                )
            except httpx.TimeoutException as e:
                raise NetworkError(f"Request timeout: {e}") from e
            except httpx.RequestError as e:
                raise NetworkError(f"Request failed: {e}") from e

            return self._handle_response(response)

        def get(self, path: str, params: dict[str, Any] | None = None) -> Any:
            \"\"\"Make a GET request.\"\"\"
            return self.request("GET", path, params=params)

        def post(self, path: str, json: dict[str, Any] | None = None) -> Any:
            \"\"\"Make a POST request.\"\"\"
            return self.request("POST", path, json=json)

        def put(self, path: str, json: dict[str, Any] | None = None) -> Any:
            \"\"\"Make a PUT request.\"\"\"
            return self.request("PUT", path, json=json)

        def patch(self, path: str, json: dict[str, Any] | None = None) -> Any:
            \"\"\"Make a PATCH request.\"\"\"
            return self.request("PATCH", path, json=json)

        def delete(self, path: str, json: dict[str, Any] | None = None) -> Any:
            \"\"\"Make a DELETE request.\"\"\"
            return self.request("DELETE", path, json=json)

        def _build_headers(self) -> dict[str, str]:
            headers = {
                "Content-Type": "application/json",
                "Accept": "application/json",
                **self.config.headers,
            }
            if self.config.api_key:
                headers["Authorization"] = f"Bearer {self.config.api_key}"
            return headers

        def _handle_response(self, response: httpx.Response) -> Any:
            try:
                data = response.json()
            except Exception:
                raise ApiError(
                    message="Invalid JSON response",
                    code="INVALID_RESPONSE",
                    status=response.status_code,
                )

            if self.config.debug:
                print(f"[Prismatic] Response: {data}")

            if not data.get("ok", False):
                self._raise_error(response.status_code, data)

            return data.get("data")

        def _raise_error(self, status: int, data: dict[str, Any]) -> None:
            error_msg = data.get("error", "Unknown error")
            error_code = data.get("code", "UNKNOWN_ERROR")
            details = data.get("details")

            if status == 401:
                raise AuthenticationError(error_msg)
            if status == 429:
                raise RateLimitError(error_msg)
            if error_code == "VALIDATION_ERROR":
                raise ValidationError(error_msg, details)

            raise ApiError(
                message=error_msg,
                code=error_code,
                status=status,
                details=details,
            )

    #{async_client}
    """
  end

  defp generate_async_client do
    """
    class AsyncPrismaticClient:
        \"\"\"
        Asynchronous client for the Prismatic API.

        Example:
            >>> async with AsyncPrismaticClient(api_key="prism_xxx") as client:
            ...     health = await client.get("/api/v1/health")
        \"\"\"

        def __init__(
            self,
            base_url: str = "http://localhost:4004",
            api_key: str | None = None,
            timeout: float = 30.0,
            headers: dict[str, str] | None = None,
            debug: bool = False,
        ) -> None:
            self.config = ClientConfig(
                base_url=base_url,
                api_key=api_key,
                timeout=timeout,
                headers=headers or {},
                debug=debug,
            )
            self._client: httpx.AsyncClient | None = None

        async def __aenter__(self) -> AsyncPrismaticClient:
            self._client = httpx.AsyncClient(
                base_url=self.config.base_url,
                timeout=self.config.timeout,
                headers=self._build_headers(),
            )
            return self

        async def __aexit__(self, *args: Any) -> None:
            await self.close()

        async def close(self) -> None:
            \"\"\"Close the HTTP client.\"\"\"
            if self._client:
                await self._client.aclose()
                self._client = None

        def set_api_key(self, api_key: str) -> None:
            \"\"\"Set the API key.\"\"\"
            self.config.api_key = api_key
            if self._client:
                self._client.headers["Authorization"] = f"Bearer {api_key}"

        async def request(
            self,
            method: str,
            path: str,
            *,
            params: dict[str, Any] | None = None,
            json: dict[str, Any] | None = None,
            headers: dict[str, str] | None = None,
        ) -> Any:
            \"\"\"Make an async API request.\"\"\"
            if not self._client:
                raise RuntimeError("Client not initialized. Use 'async with' context manager.")

            url = path if path.startswith("http") else path

            if self.config.debug:
                print(f"[Prismatic] {method} {url}")

            try:
                response = await self._client.request(
                    method,
                    url,
                    params=params,
                    json=json,
                    headers=headers,
                )
            except httpx.TimeoutException as e:
                raise NetworkError(f"Request timeout: {e}") from e
            except httpx.RequestError as e:
                raise NetworkError(f"Request failed: {e}") from e

            return self._handle_response(response)

        async def get(self, path: str, params: dict[str, Any] | None = None) -> Any:
            \"\"\"Make an async GET request.\"\"\"
            return await self.request("GET", path, params=params)

        async def post(self, path: str, json: dict[str, Any] | None = None) -> Any:
            \"\"\"Make an async POST request.\"\"\"
            return await self.request("POST", path, json=json)

        async def put(self, path: str, json: dict[str, Any] | None = None) -> Any:
            \"\"\"Make an async PUT request.\"\"\"
            return await self.request("PUT", path, json=json)

        async def patch(self, path: str, json: dict[str, Any] | None = None) -> Any:
            \"\"\"Make an async PATCH request.\"\"\"
            return await self.request("PATCH", path, json=json)

        async def delete(self, path: str, json: dict[str, Any] | None = None) -> Any:
            \"\"\"Make an async DELETE request.\"\"\"
            return await self.request("DELETE", path, json=json)

        def _build_headers(self) -> dict[str, str]:
            headers = {
                "Content-Type": "application/json",
                "Accept": "application/json",
                **self.config.headers,
            }
            if self.config.api_key:
                headers["Authorization"] = f"Bearer {self.config.api_key}"
            return headers

        def _handle_response(self, response: httpx.Response) -> Any:
            try:
                data = response.json()
            except Exception:
                raise ApiError(
                    message="Invalid JSON response",
                    code="INVALID_RESPONSE",
                    status=response.status_code,
                )

            if self.config.debug:
                print(f"[Prismatic] Response: {data}")

            if not data.get("ok", False):
                self._raise_error(response.status_code, data)

            return data.get("data")

        def _raise_error(self, status: int, data: dict[str, Any]) -> None:
            error_msg = data.get("error", "Unknown error")
            error_code = data.get("code", "UNKNOWN_ERROR")
            details = data.get("details")

            if status == 401:
                raise AuthenticationError(error_msg)
            if status == 429:
                raise RateLimitError(error_msg)
            if error_code == "VALIDATION_ERROR":
                raise ValidationError(error_msg, details)

            raise ApiError(
                message=error_msg,
                code=error_code,
                status=status,
                details=details,
            )
    """
  end

  # Private Functions - Models Generation

  defp generate_models(endpoints) do
    models =
      endpoints
      |> Enum.map(&endpoint_to_model/1)
      |> Enum.join("\n\n")

    """
    \"\"\"
    Pydantic models for Prismatic API request/response validation.
    \"\"\"

    from __future__ import annotations

    from datetime import datetime, date
    from typing import Any, Generic, TypeVar
    from pydantic import BaseModel, Field
    from uuid import UUID

    T = TypeVar("T")

    # Common models
    class PaginationParams(BaseModel):
        \"\"\"Pagination parameters.\"\"\"
        page: int | None = Field(default=1, ge=1)
        per_page: int | None = Field(default=20, ge=1, le=100)
        limit: int | None = Field(default=None, ge=1, le=100)
        offset: int | None = Field(default=None, ge=0)

    class PaginatedResponse(BaseModel, Generic[T]):
        \"\"\"Paginated response wrapper.\"\"\"
        items: list[T]
        total: int
        page: int
        per_page: int
        total_pages: int

    class ResponseMeta(BaseModel):
        \"\"\"Response metadata.\"\"\"
        request_id: str
        timestamp: datetime

    class SuccessResponse(BaseModel, Generic[T]):
        \"\"\"Successful API response.\"\"\"
        ok: bool = True
        data: T
        meta: ResponseMeta | None = None

    class ErrorResponse(BaseModel):
        \"\"\"Error API response.\"\"\"
        ok: bool = False
        error: str
        code: str
        details: dict[str, list[str]] | None = None

    # Endpoint-specific models
    #{models}
    """
  end

  defp endpoint_to_model(endpoint) do
    class_name = to_class_name("#{endpoint.app_name}_#{endpoint.action_name}")

    request_model = generate_request_model(endpoint, class_name)
    response_model = generate_response_model(endpoint, class_name)

    """
    #{request_model}

    #{response_model}
    """
  end

  defp generate_request_model(endpoint, class_name) do
    if endpoint.param_specs == [] do
      """
      class #{class_name}Request(BaseModel):
          \"\"\"Request model for #{endpoint.action_name}.\"\"\"
          pass
      """
    else
      fields =
        endpoint.param_specs
        |> Enum.map(fn param ->
          py_type = elixir_type_to_python(param.type)
          default = if param.required, do: "...", else: "None"
          full_type = if param.required, do: py_type, else: "#{py_type} | None"
          "    #{param.name}: #{full_type} = #{default}"
        end)
        |> Enum.join("\n")

      """
      class #{class_name}Request(BaseModel):
          \"\"\"Request model for #{endpoint.action_name}.\"\"\"
      #{fields}
      """
    end
  end

  defp generate_response_model(endpoint, class_name) do
    """
    class #{class_name}Response(BaseModel):
        \"\"\"Response model for #{endpoint.action_name}.\"\"\"
        pass  # Response model: derive fields from endpoint return type spec when available
    """
  end

  defp elixir_type_to_python(type) do
    case type do
      {:type, _, :binary, _} -> "str"
      {:type, _, :integer, _} -> "int"
      {:type, _, :pos_integer, _} -> "int"
      {:type, _, :non_neg_integer, _} -> "int"
      {:type, _, :float, _} -> "float"
      {:type, _, :boolean, _} -> "bool"
      {:type, _, :atom, _} -> "str"
      {:type, _, :any, _} -> "Any"
      {:type, _, nil, _} -> "None"
      {:type, _, :list, [inner]} -> "list[#{elixir_type_to_python(inner)}]"
      {:type, _, :map, _} -> "dict[str, Any]"
      {:remote_type, _, [{:atom, _, String}, {:atom, _, :t}, _]} -> "str"
      {:remote_type, _, [{:atom, _, DateTime}, _, _]} -> "datetime"
      {:remote_type, _, [{:atom, _, Date}, _, _]} -> "date"
      _ -> "Any"
    end
  end

  # Private Functions - Errors Generation

  defp generate_errors do
    """
    \"\"\"
    Error classes for Prismatic API client.
    \"\"\"

    from __future__ import annotations

    from typing import Any

    class PrismaticError(Exception):
        \"\"\"Base exception for Prismatic API errors.\"\"\"

        def __init__(self, message: str) -> None:
            self.message = message
            super().__init__(message)

    class ApiError(PrismaticError):
        \"\"\"API returned an error response.\"\"\"

        def __init__(
            self,
            message: str,
            code: str,
            status: int,
            details: dict[str, list[str]] | None = None,
        ) -> None:
            super().__init__(message)
            self.code = code
            self.status = status
            self.details = details

        def is_not_found(self) -> bool:
            return self.code == "NOT_FOUND" or self.status == 404

        def is_unauthorized(self) -> bool:
            return self.code == "UNAUTHORIZED" or self.status == 401

        def is_forbidden(self) -> bool:
            return self.code == "FORBIDDEN" or self.status == 403

        def is_rate_limited(self) -> bool:
            return self.code == "RATE_LIMITED" or self.status == 429

    class ValidationError(PrismaticError):
        \"\"\"Request validation failed.\"\"\"

        def __init__(
            self,
            message: str,
            details: dict[str, list[str]] | None = None,
        ) -> None:
            super().__init__(message)
            self.details = details or {}

        def get_field_errors(self, field: str) -> list[str]:
            return self.details.get(field, [])

        def has_field_error(self, field: str) -> bool:
            return len(self.get_field_errors(field)) > 0

    class NetworkError(PrismaticError):
        \"\"\"Network-level error (timeout, connection refused, etc.).\"\"\"
        pass

    class AuthenticationError(PrismaticError):
        \"\"\"Authentication failed.\"\"\"
        pass

    class RateLimitError(PrismaticError):
        \"\"\"Rate limit exceeded.\"\"\"
        pass
    """
  end

  # Private Functions - Utils Generation

  defp generate_utils do
    """
    \"\"\"
    Utility functions for Prismatic API client.
    \"\"\"

    from __future__ import annotations

    import asyncio
    from typing import Callable, TypeVar, Awaitable

    T = TypeVar("T")

    async def retry_async(
        fn: Callable[[], Awaitable[T]],
        max_retries: int = 3,
        initial_delay: float = 1.0,
        max_delay: float = 30.0,
        should_retry: Callable[[Exception], bool] | None = None,
    ) -> T:
        \"\"\"
        Retry an async function with exponential backoff.

        Args:
            fn: Async function to retry
            max_retries: Maximum number of retries
            initial_delay: Initial delay between retries (seconds)
            max_delay: Maximum delay between retries (seconds)
            should_retry: Function to determine if error is retryable

        Returns:
            Result of the function call

        Raises:
            The last exception if all retries fail
        \"\"\"
        if should_retry is None:
            should_retry = lambda _: True

        last_error: Exception | None = None

        for attempt in range(max_retries + 1):
            try:
                return await fn()
            except Exception as e:
                last_error = e
                if attempt == max_retries or not should_retry(e):
                    raise

                delay = min(initial_delay * (2 ** attempt), max_delay)
                await asyncio.sleep(delay)

        if last_error:
            raise last_error
        raise RuntimeError("Unexpected retry loop exit")

    def retry_sync(
        fn: Callable[[], T],
        max_retries: int = 3,
        initial_delay: float = 1.0,
        max_delay: float = 30.0,
        should_retry: Callable[[Exception], bool] | None = None,
    ) -> T:
        \"\"\"
        Retry a sync function with exponential backoff.
        \"\"\"
        import time

        if should_retry is None:
            should_retry = lambda _: True

        last_error: Exception | None = None

        for attempt in range(max_retries + 1):
            try:
                return fn()
            except Exception as e:
                last_error = e
                if attempt == max_retries or not should_retry(e):
                    raise

                delay = min(initial_delay * (2 ** attempt), max_delay)
                time.sleep(delay)

        if last_error:
            raise last_error
        raise RuntimeError("Unexpected retry loop exit")
    """
  end

  # Private Functions - Module Endpoints Generation

  defp generate_module_endpoints(module_name, endpoints) do
    class_name = to_class_name(module_name)

    methods =
      endpoints
      |> Enum.map(&generate_endpoint_method/1)
      |> Enum.join("\n\n")

    async_methods =
      endpoints
      |> Enum.map(&generate_async_endpoint_method/1)
      |> Enum.join("\n\n")

    """
    \"\"\"
    #{class_name} API endpoints.
    \"\"\"

    from __future__ import annotations

    from typing import TYPE_CHECKING, Any

    if TYPE_CHECKING:
        from prismatic_api.client import PrismaticClient, AsyncPrismaticClient

    class #{class_name}Endpoints:
        \"\"\"
        Synchronous #{module_name} endpoints.

        Example:
            >>> client = PrismaticClient(api_key="prism_xxx")
            >>> endpoints = #{class_name}Endpoints(client)
            >>> result = endpoints.some_action()
        \"\"\"

        def __init__(self, client: PrismaticClient) -> None:
            self._client = client

    #{methods}

    class Async#{class_name}Endpoints:
        \"\"\"
        Asynchronous #{module_name} endpoints.

        Example:
            >>> async with AsyncPrismaticClient(api_key="prism_xxx") as client:
            ...     endpoints = Async#{class_name}Endpoints(client)
            ...     result = await endpoints.some_action()
        \"\"\"

        def __init__(self, client: AsyncPrismaticClient) -> None:
            self._client = client

    #{async_methods}
    """
  end

  defp generate_endpoint_method(endpoint) do
    method_name = endpoint.action_name
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    http_method = endpoint.http_method |> to_string()

    params_signature = build_params_signature(endpoint.param_specs)
    docstring = endpoint.doc || "Execute #{endpoint.action_name} operation."

    body =
      case http_method do
        "get" ->
          if endpoint.param_specs == [] do
            "return self._client.get(\"#{path}\")"
          else
            params_dict = build_params_dict(endpoint.param_specs)
            "return self._client.get(\"#{path}\", params=#{params_dict})"
          end

        _ ->
          if endpoint.param_specs == [] do
            "return self._client.#{http_method}(\"#{path}\")"
          else
            params_dict = build_params_dict(endpoint.param_specs)
            "return self._client.#{http_method}(\"#{path}\", json=#{params_dict})"
          end
      end

    """
        def #{method_name}(self#{params_signature}) -> Any:
            \"\"\"#{String.split(docstring, "\n") |> List.first() |> String.trim()}\"\"\"
            #{body}
    """
  end

  defp generate_async_endpoint_method(endpoint) do
    method_name = endpoint.action_name
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    http_method = endpoint.http_method |> to_string()

    params_signature = build_params_signature(endpoint.param_specs)
    docstring = endpoint.doc || "Execute #{endpoint.action_name} operation."

    body =
      case http_method do
        "get" ->
          if endpoint.param_specs == [] do
            "return await self._client.get(\"#{path}\")"
          else
            params_dict = build_params_dict(endpoint.param_specs)
            "return await self._client.get(\"#{path}\", params=#{params_dict})"
          end

        _ ->
          if endpoint.param_specs == [] do
            "return await self._client.#{http_method}(\"#{path}\")"
          else
            params_dict = build_params_dict(endpoint.param_specs)
            "return await self._client.#{http_method}(\"#{path}\", json=#{params_dict})"
          end
      end

    """
        async def #{method_name}(self#{params_signature}) -> Any:
            \"\"\"#{String.split(docstring, "\n") |> List.first() |> String.trim()}\"\"\"
            #{body}
    """
  end

  defp build_params_signature([]), do: ""

  defp build_params_signature(params) do
    sig =
      params
      |> Enum.map(fn param ->
        py_type = elixir_type_to_python(param.type)

        if param.required do
          ", #{param.name}: #{py_type}"
        else
          ", #{param.name}: #{py_type} | None = None"
        end
      end)
      |> Enum.join("")

    sig
  end

  defp build_params_dict([]), do: "{}"

  defp build_params_dict(params) do
    fields =
      params
      |> Enum.map(fn p -> "\"#{p.name}\": #{p.name}" end)
      |> Enum.join(", ")

    "{#{fields}}"
  end

  # Private Functions - Package Files

  defp generate_pyproject(opts) do
    """
    [build-system]
    requires = ["hatchling"]
    build-backend = "hatchling.build"

    [project]
    name = "#{opts.package_name}"
    version = "#{opts.version}"
    description = "Python client for the Prismatic API"
    readme = "README.md"
    requires-python = ">=3.10"
    license = "MIT"
    authors = [
        { name = "Prismatic Platform", email = "support@prismatic-platform.io" }
    ]
    keywords = ["prismatic", "api", "client", "sdk"]
    classifiers = [
        "Development Status :: 4 - Beta",
        "Intended Audience :: Developers",
        "License :: OSI Approved :: MIT License",
        "Programming Language :: Python :: 3",
        "Programming Language :: Python :: 3.10",
        "Programming Language :: Python :: 3.11",
        "Programming Language :: Python :: 3.12",
        "Typing :: Typed",
    ]
    dependencies = [
        "httpx>=0.25.0",
        "pydantic>=2.0.0",
    ]

    [project.optional-dependencies]
    dev = [
        "pytest>=7.0.0",
        "pytest-asyncio>=0.21.0",
        "mypy>=1.0.0",
        "ruff>=0.1.0",
    ]

    [project.urls]
    Homepage = "https://github.com/prismatic-platform/prismatic-api-client-python"
    Documentation = "https://docs.prismatic-platform.io/sdk/python"
    Repository = "https://github.com/prismatic-platform/prismatic-api-client-python"

    [tool.hatch.build.targets.wheel]
    packages = ["prismatic_api"]

    [tool.mypy]
    python_version = "3.10"
    strict = true

    [tool.ruff]
    target-version = "py310"
    select = ["E", "F", "I", "N", "W", "UP"]
    """
  end

  defp generate_readme(opts) do
    """
    # #{opts.package_name}

    Python client for the Prismatic API.

    ## Installation

    ```bash
    pip install #{opts.package_name}
    ```

    ## Quick Start

    ### Synchronous Client

    ```python
    from prismatic_api import PrismaticClient

    client = PrismaticClient(
        api_key="prism_your_api_key",
        base_url=os.environ.get("PRISMATIC_API_URL", "http://localhost:4004"),
    )

    # Make API calls
    health = client.get("/api/v1/health")
    print(health)
    ```

    ### Async Client

    ```python
    import asyncio
    from prismatic_api import AsyncPrismaticClient

    async def main():
        async with AsyncPrismaticClient(api_key="prism_xxx") as client:
            health = await client.get("/api/v1/health")
            print(health)

    asyncio.run(main())
    ```

    ## Using Endpoint Classes

    ```python
    from prismatic_api import PrismaticClient
    from prismatic_api.endpoints.storage import StorageEndpoints

    client = PrismaticClient(api_key="prism_xxx")
    storage = StorageEndpoints(client)

    # Use typed endpoint methods
    adapters = storage.list_adapter_names()
    ```

    ## Error Handling

    ```python
    from prismatic_api import (
        PrismaticClient,
        ApiError,
        ValidationError,
        NetworkError,
    )

    client = PrismaticClient(api_key="prism_xxx")

    try:
        result = client.get("/api/v1/resource")
    except ValidationError as e:
        print(f"Validation failed: {e.details}")
    except ApiError as e:
        print(f"API error ({e.code}): {e.message}")
    except NetworkError as e:
        print(f"Network error: {e.message}")
    ```

    ## Configuration

    ```python
    client = PrismaticClient(
        base_url=os.environ.get("PRISMATIC_API_URL", "http://localhost:4004"),  # API base URL
        api_key="prism_xxx",                        # API key
        timeout=30.0,                               # Request timeout (seconds)
        debug=True,                                 # Enable debug logging
        headers={                                   # Custom headers
          IO.puts(
            "X-Custom-Header": "value"
        }
    )
    ```

    ## License

    MIT
    """
  end

  # Private Functions - Utilities

  defp to_class_name(string) do
    string
    |> to_string()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join("")
  end
end
