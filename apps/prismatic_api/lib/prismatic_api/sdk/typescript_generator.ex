defmodule PrismaticApi.SDK.TypeScriptGenerator do
  @moduledoc """
  TypeScript/JavaScript SDK generator for the Prismatic API.

  Generates a fully typed TypeScript client SDK from the OpenAPI specification,
  complete with request/response types, error handling, and modern async/await patterns.

  ## Features

  - **Full Type Safety**: TypeScript interfaces for all requests and responses
  - **Modern Patterns**: Async/await with proper error handling
  - **Tree Shakeable**: Modular exports for optimal bundle size
  - **Runtime Validation**: Optional Zod schema validation
  - **Multiple Runtimes**: Works in Node.js, browsers, Deno, Bun

  ## Generated Structure

  ```
  prismatic-api-client/
  |-- src/
  |   |-- index.ts         # Main entry point
  |   |-- client.ts        # API client class
  |   |-- types.ts         # TypeScript interfaces
  |   |-- endpoints/       # Per-module endpoint functions
  |   |   |-- storage.ts
  |   |   |-- perimeter.ts
  |   |   `-- ...
  |   |-- errors.ts        # Error classes
  |   `-- utils.ts         # Helper utilities
  |-- package.json
  |-- tsconfig.json
  `-- README.md
  ```
  """

  alias PrismaticApi.Discovery.Registry

  @type generation_options :: %{
          package_name: String.t(),
          version: String.t(),
          output_dir: String.t(),
          include_zod: boolean(),
          include_tests: boolean()
        }

  @default_options %{
    package_name: "@prismatic/api-client",
    version: "1.0.0",
    output_dir: "generated/typescript",
    include_zod: true,
    include_tests: true
  }

  # Public API

  @doc """
  Generates a complete TypeScript SDK.
  """
  @spec generate(generation_options()) :: {:ok, map()} | {:error, term()}
  def generate(options \\ %{}) do
    opts = Map.merge(@default_options, options)
    endpoints = Registry.all_endpoints()
    by_module = Enum.group_by(endpoints, & &1.app_name)

    files = %{
      "src/index.ts" => generate_index(by_module),
      "src/client.ts" => generate_client(),
      "src/types.ts" => generate_types(endpoints),
      "src/errors.ts" => generate_errors(),
      "src/utils.ts" => generate_utils(),
      "package.json" => generate_package_json(opts),
      "tsconfig.json" => generate_tsconfig(),
      "README.md" => generate_readme(opts)
    }

    # Generate per-module endpoint files
    module_files =
      for {module_name, module_endpoints} <- by_module, into: %{} do
        {"src/endpoints/#{module_name}.ts",
         generate_module_endpoints(module_name, module_endpoints)}
      end

    all_files = Map.merge(files, module_files)

    if opts.include_zod do
      all_files = Map.put(all_files, "src/schemas.ts", generate_zod_schemas(endpoints))
      {:ok, all_files}
    else
      {:ok, all_files}
    end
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

  @doc """
  Returns the SDK as a single bundled file (for quick testing).
  """
  @spec generate_bundle() :: String.t()
  def generate_bundle do
    endpoints = Registry.all_endpoints()
    by_module = Enum.group_by(endpoints, & &1.app_name)

    """
    #{generate_bundle_header()}

    #{generate_types(endpoints)}

    #{generate_errors()}

    #{generate_client()}

    #{generate_bundled_endpoints(by_module)}

    export { PrismaticClient, PrismaticError, ApiError, ValidationError };
    """
  end

  # Private Functions - Index Generation

  defp generate_index(by_module) do
    module_exports =
      by_module
      |> Map.keys()
      |> Enum.sort()
      |> Enum.map(fn name -> "export * from './endpoints/#{name}';" end)
      |> Enum.join("\n")

    """
    /**
     * Prismatic API TypeScript Client
     *
     * Auto-generated from OpenAPI specification
     * Generated at: #{DateTime.utc_now() |> DateTime.to_iso8601()}
     *
     * @packageDocumentation
     */

    // Core exports
    export { PrismaticClient, type ClientConfig } from './client';
    export { PrismaticError, ApiError, ValidationError, NetworkError } from './errors';
    export * from './types';

    // Endpoint modules
    #{module_exports}

    // Default client instance
    import { PrismaticClient } from './client';
    export const prismatic = new PrismaticClient();
    """
  end

  # Private Functions - Client Generation

  defp generate_client do
    """
    /**
     * Prismatic API Client
     *
     * Main client class for interacting with the Prismatic API.
     */

    import { ApiError, NetworkError, ValidationError } from './errors';

    export interface ClientConfig {
      /** API base URL */
      baseUrl?: string;
      /** API key for authentication */
      apiKey?: string;
      /** Request timeout in milliseconds */
      timeout?: number;
      /** Custom fetch implementation */
      fetch?: typeof fetch;
      /** Custom headers to include in all requests */
      headers?: Record<string, string>;
      /** Enable debug logging */
      debug?: boolean;
    }

    export interface RequestOptions {
      method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';
      body?: unknown;
      headers?: Record<string, string>;
      params?: Record<string, unknown>;
      timeout?: number;
    }

    export interface ApiResponse<T> {
      ok: boolean;
      data?: T;
      error?: string;
      code?: string;
      details?: Record<string, string[]>;
      meta?: {
        request_id: string;
        timestamp: string;
      };
    }

    const DEFAULT_BASE_URL = 'http://localhost:4004';
    const DEFAULT_TIMEOUT = 30000;

    export class PrismaticClient {
      private config: Required<Omit<ClientConfig, 'fetch'>> & { fetch: typeof fetch };

      constructor(config: ClientConfig = {}) {
        this.config = {
          baseUrl: config.baseUrl ?? DEFAULT_BASE_URL,
          apiKey: config.apiKey ?? '',
          timeout: config.timeout ?? DEFAULT_TIMEOUT,
          fetch: config.fetch ?? globalThis.fetch.bind(globalThis),
          headers: config.headers ?? {},
          debug: config.debug ?? false,
        };
      }

      /**
       * Configure the client
       */
      configure(config: Partial<ClientConfig>): void {
        Object.assign(this.config, config);
      }

      /**
       * Set the API key
       */
      setApiKey(apiKey: string): void {
        this.config.apiKey = apiKey;
      }

      /**
       * Make an API request
       */
      async request<T>(path: string, options: RequestOptions = {}): Promise<T> {
        const url = this.buildUrl(path, options.params);
        const headers = this.buildHeaders(options.headers);
        const controller = new AbortController();
        const timeout = options.timeout ?? this.config.timeout;

        const timeoutId = setTimeout(() => controller.abort(), timeout);

        try {
          if (this.config.debug) {
            console.log(`[Prismatic] ${options.method ?? 'GET'} ${url}`);
          }

          const response = await this.config.fetch(url, {
            method: options.method ?? 'GET',
            headers,
            body: options.body ? JSON.stringify(options.body) : undefined,
            signal: controller.signal,
          });

          clearTimeout(timeoutId);

          const json: ApiResponse<T> = await response.json();

          if (this.config.debug) {
            console.log(`[Prismatic] Response:`, json);
          }

          if (!json.ok) {
            if (json.code === 'VALIDATION_ERROR') {
              throw new ValidationError(json.error ?? 'Validation failed', json.details);
            }
            throw new ApiError(
              json.error ?? 'Request failed',
              json.code ?? 'UNKNOWN_ERROR',
              response.status,
              json.details
            );
          }

          return json.data as T;
        } catch (error) {
          clearTimeout(timeoutId);

          if (error instanceof ApiError || error instanceof ValidationError) {
            throw error;
          }

          if (error instanceof Error) {
            if (error.name === 'AbortError') {
              throw new NetworkError(`Request timeout after ${timeout}ms`);
            }
            throw new NetworkError(error.message);
          }

          throw new NetworkError('Unknown error occurred');
        }
      }

      /**
       * GET request helper
       */
      async get<T>(path: string, params?: Record<string, unknown>): Promise<T> {
        return this.request<T>(path, { method: 'GET', params });
      }

      /**
       * POST request helper
       */
      async post<T>(path: string, body?: unknown, params?: Record<string, unknown>): Promise<T> {
        return this.request<T>(path, { method: 'POST', body, params });
      }

      /**
       * PUT request helper
       */
      async put<T>(path: string, body?: unknown): Promise<T> {
        return this.request<T>(path, { method: 'PUT', body });
      }

      /**
       * PATCH request helper
       */
      async patch<T>(path: string, body?: unknown): Promise<T> {
        return this.request<T>(path, { method: 'PATCH', body });
      }

      /**
       * DELETE request helper
       */
      async delete<T>(path: string, body?: unknown): Promise<T> {
        return this.request<T>(path, { method: 'DELETE', body });
      }

      private buildUrl(path: string, params?: Record<string, unknown>): string {
        const url = new URL(path, this.config.baseUrl);

        if (params) {
          for (const [key, value] of Object.entries(params)) {
            if (value !== undefined && value !== null) {
              url.searchParams.set(key, String(value));
            }
          }
        }

        return url.toString();
      }

      private buildHeaders(custom?: Record<string, string>): Record<string, string> {
        const headers: Record<string, string> = {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          ...this.config.headers,
          ...custom,
        };

        if (this.config.apiKey) {
          headers['Authorization'] = `Bearer ${this.config.apiKey}`;
        }

        return headers;
      }
    }
    """
  end

  # Private Functions - Types Generation

  defp generate_types(endpoints) do
    interfaces =
      endpoints
      |> Enum.map(&endpoint_to_interfaces/1)
      |> Enum.join("\n\n")

    """
    /**
     * TypeScript type definitions for Prismatic API
     *
     * Auto-generated from @spec annotations
     */

    // Common types
    export type UUID = string;
    export type DateTime = string;
    export type Date = string;

    // Pagination types
    export interface PaginationParams {
      page?: number;
      per_page?: number;
      limit?: number;
      offset?: number;
    }

    export interface PaginatedResponse<T> {
      items: T[];
      total: number;
      page: number;
      per_page: number;
      total_pages: number;
    }

    // Common response types
    export interface SuccessResponse<T = unknown> {
      ok: true;
      data: T;
      meta?: ResponseMeta;
    }

    export interface ErrorResponse {
      ok: false;
      error: string;
      code: string;
      details?: Record<string, string[]>;
    }

    export interface ResponseMeta {
      request_id: string;
      timestamp: string;
    }

    // Endpoint-specific types
    #{interfaces}
    """
  end

  defp endpoint_to_interfaces(endpoint) do
    pascal_name = to_pascal_case("#{endpoint.app_name}_#{endpoint.action_name}")

    request_interface = generate_request_interface(endpoint, pascal_name)
    response_interface = generate_response_interface(endpoint, pascal_name)

    """
    #{request_interface}

    #{response_interface}
    """
  end

  defp generate_request_interface(endpoint, pascal_name) do
    if endpoint.parameters == [] do
      "export type #{pascal_name}Request = Record<string, never>;"
    else
      fields =
        endpoint.parameters
        |> Enum.map(fn param ->
          optional = if param.required, do: "", else: "?"
          ts_type = elixir_type_to_typescript(param.type)
          "  #{param.name}#{optional}: #{ts_type};"
        end)
        |> Enum.join("\n")

      """
      export interface #{pascal_name}Request {
      #{fields}
      }
      """
    end
  end

  defp generate_response_interface(endpoint, pascal_name) do
    return_type = infer_return_type(endpoint)

    """
    export type #{pascal_name}Response = #{return_type};
    """
  end

  defp elixir_type_to_typescript(type) do
    case type do
      {:type, _, :binary, _} -> "string"
      {:type, _, :integer, _} -> "number"
      {:type, _, :pos_integer, _} -> "number"
      {:type, _, :non_neg_integer, _} -> "number"
      {:type, _, :float, _} -> "number"
      {:type, _, :boolean, _} -> "boolean"
      {:type, _, :atom, _} -> "string"
      {:type, _, :any, _} -> "unknown"
      {:type, _, nil, _} -> "null"
      {:type, _, :list, [inner]} -> "#{elixir_type_to_typescript(inner)}[]"
      {:type, _, :map, _} -> "Record<string, unknown>"
      {:remote_type, _, [{:atom, _, String}, {:atom, _, :t}, _]} -> "string"
      {:remote_type, _, [{:atom, _, DateTime}, _, _]} -> "DateTime"
      {:remote_type, _, [{:atom, _, Date}, _, _]} -> "Date"
      _ -> "unknown"
    end
  end

  defp infer_return_type(endpoint) do
    action = endpoint.action_name

    cond do
      String.starts_with?(action, "list_") -> "PaginatedResponse<Record<string, unknown>>"
      String.starts_with?(action, "get_") -> "Record<string, unknown>"
      String.starts_with?(action, "create_") -> "{ id: string } & Record<string, unknown>"
      String.starts_with?(action, "update_") -> "Record<string, unknown>"
      String.starts_with?(action, "delete_") -> "{ deleted: boolean }"
      String.starts_with?(action, "count_") -> "{ count: number }"
      true -> "Record<string, unknown>"
    end
  end

  # Private Functions - Errors Generation

  defp generate_errors do
    """
    /**
     * Error classes for Prismatic API
     */

    export class PrismaticError extends Error {
      constructor(message: string) {
        super(message);
        this.name = 'PrismaticError';
      }
    }

    export class ApiError extends PrismaticError {
      readonly code: string;
      readonly status: number;
      readonly details?: Record<string, string[]>;

      constructor(
        message: string,
        code: string,
        status: number,
        details?: Record<string, string[]>
      ) {
        super(message);
        this.name = 'ApiError';
        this.code = code;
        this.status = status;
        this.details = details;
      }

      isNotFound(): boolean {
        return this.code === 'NOT_FOUND' || this.status === 404;
      }

      isUnauthorized(): boolean {
        return this.code === 'UNAUTHORIZED' || this.status === 401;
      }

      isForbidden(): boolean {
        return this.code === 'FORBIDDEN' || this.status === 403;
      }

      isRateLimited(): boolean {
        return this.code === 'RATE_LIMITED' || this.status === 429;
      }
    }

    export class ValidationError extends PrismaticError {
      readonly details?: Record<string, string[]>;

      constructor(message: string, details?: Record<string, string[]>) {
        super(message);
        this.name = 'ValidationError';
        this.details = details;
      }

      getFieldErrors(field: string): string[] {
        return this.details?.[field] ?? [];
      }

      hasFieldError(field: string): boolean {
        return (this.details?.[field]?.length ?? 0) > 0;
      }
    }

    export class NetworkError extends PrismaticError {
      constructor(message: string) {
        super(message);
        this.name = 'NetworkError';
      }
    }
    """
  end

  # Private Functions - Utils Generation

  defp generate_utils do
    """
    /**
     * Utility functions for Prismatic API client
     */

    /**
     * Sleep for a given number of milliseconds
     */
    export const sleep = (ms: number): Promise<void> =>
      new Promise(resolve => setTimeout(resolve, ms));

    /**
     * Retry a function with exponential backoff
     */
    export async function retry<T>(
      fn: () => Promise<T>,
      options: {
        maxRetries?: number;
        initialDelay?: number;
        maxDelay?: number;
        shouldRetry?: (error: unknown) => boolean;
      } = {}
    ): Promise<T> {
      const {
        maxRetries = 3,
        initialDelay = 1000,
        maxDelay = 30000,
        shouldRetry = () => true,
      } = options;

      let lastError: unknown;

      for (let attempt = 0; attempt <= maxRetries; attempt++) {
        try {
          return await fn();
        } catch (error) {
          lastError = error;

          if (attempt === maxRetries || !shouldRetry(error)) {
            throw error;
          }

          const delay = Math.min(initialDelay * Math.pow(2, attempt), maxDelay);
          await sleep(delay);
        }
      }

      throw lastError;
    }

    /**
     * Build query string from parameters
     */
    export function buildQueryString(params: Record<string, unknown>): string {
      const searchParams = new URLSearchParams();

      for (const [key, value] of Object.entries(params)) {
        if (value !== undefined && value !== null) {
          if (Array.isArray(value)) {
            value.forEach(v => searchParams.append(key, String(v)));
          } else {
            searchParams.set(key, String(value));
          }
        }
      }

      const query = searchParams.toString();
      return query ? `?${query}` : '';
    }

    /**
     * Deep merge objects
     */
    export function deepMerge<T extends Record<string, unknown>>(
      target: T,
      ...sources: Partial<T>[]
    ): T {
      const result = { ...target };

      for (const source of sources) {
        for (const key of Object.keys(source) as (keyof T)[]) {
          const targetValue = result[key];
          const sourceValue = source[key];

          if (
            isObject(targetValue) &&
            isObject(sourceValue)
          ) {
            result[key] = deepMerge(
              targetValue as Record<string, unknown>,
              sourceValue as Record<string, unknown>
            ) as T[keyof T];
          } else if (sourceValue !== undefined) {
            result[key] = sourceValue as T[keyof T];
          }
        }
      }

      return result;
    }

    function isObject(value: unknown): value is Record<string, unknown> {
      return typeof value === 'object' && value !== null && !Array.isArray(value);
    }
    """
  end

  # Private Functions - Module Endpoints Generation

  defp generate_module_endpoints(module_name, endpoints) do
    pascal_module = to_pascal_case(module_name)

    functions =
      endpoints
      |> Enum.map(&generate_endpoint_function/1)
      |> Enum.join("\n\n")

    """
    /**
     * #{pascal_module} API endpoints
     *
     * Auto-generated from #{module_name} facade module
     */

    import { PrismaticClient } from '../client';

    // Default client instance (can be overridden)
    let client = new PrismaticClient();

    /**
     * Set the client instance for this module
     */
    export function setClient(newClient: PrismaticClient): void {
      client = newClient;
    }

    #{functions}
    """
  end

  defp generate_endpoint_function(endpoint) do
    func_name = to_camel_case(endpoint.action_name)
    pascal_name = to_pascal_case("#{endpoint.app_name}_#{endpoint.action_name}")
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    method = endpoint.http_method |> to_string() |> String.upcase()

    params_type =
      if endpoint.parameters == [] do
        ""
      else
        "params: #{pascal_name}Request"
      end

    # Generate JSDoc
    doc = endpoint.doc || "Execute #{endpoint.action_name} operation"

    param_docs =
      endpoint.parameters
      |> Enum.map(fn p ->
        "   * @param params.#{p.name} - #{if p.required, do: "Required", else: "Optional"}"
      end)
      |> Enum.join("\n")

    body =
      case method do
        "GET" ->
          if endpoint.parameters == [] do
            "return client.get<#{pascal_name}Response>('#{path}');"
          else
            "return client.get<#{pascal_name}Response>('#{path}', params);"
          end

        _ ->
          if endpoint.parameters == [] do
            "return client.#{String.downcase(method)}<#{pascal_name}Response>('#{path}');"
          else
            "return client.#{String.downcase(method)}<#{pascal_name}Response>('#{path}', params);"
          end
      end

    """
    /**
     * #{String.split(doc, "\n") |> List.first() |> String.trim()}
     *
    #{param_docs}
     * @returns Promise resolving to #{pascal_name}Response
     */
    export async function #{func_name}(#{params_type}): Promise<#{pascal_name}Response> {
      #{body}
    }
    """
  end

  # Private Functions - Zod Schemas Generation

  defp generate_zod_schemas(endpoints) do
    schemas =
      endpoints
      |> Enum.map(&endpoint_to_zod_schema/1)
      |> Enum.join("\n\n")

    """
    /**
     * Zod validation schemas for Prismatic API
     *
     * Use these for runtime validation of request/response data
     */

    import { z } from 'zod';

    // Common schemas
    export const UUIDSchema = z.string().uuid();
    export const DateTimeSchema = z.string().datetime();
    export const DateSchema = z.string().date();

    // Pagination schema
    export const PaginationSchema = z.object({
      page: z.number().int().positive().optional(),
      per_page: z.number().int().positive().max(100).optional(),
      limit: z.number().int().positive().max(100).optional(),
      offset: z.number().int().nonnegative().optional(),
    });

    // Endpoint-specific schemas
    #{schemas}
    """
  end

  defp endpoint_to_zod_schema(endpoint) do
    pascal_name = to_pascal_case("#{endpoint.app_name}_#{endpoint.action_name}")

    fields =
      endpoint.parameters
      |> Enum.map(fn param ->
        zod_type = elixir_type_to_zod(param.type)
        field = if param.required, do: zod_type, else: "#{zod_type}.optional()"
        "  #{param.name}: #{field},"
      end)
      |> Enum.join("\n")

    if fields == "" do
      "export const #{pascal_name}RequestSchema = z.object({});"
    else
      """
      export const #{pascal_name}RequestSchema = z.object({
      #{fields}
      });
      """
    end
  end

  defp elixir_type_to_zod(type) do
    case type do
      {:type, _, :binary, _} -> "z.string()"
      {:type, _, :integer, _} -> "z.number().int()"
      {:type, _, :pos_integer, _} -> "z.number().int().positive()"
      {:type, _, :non_neg_integer, _} -> "z.number().int().nonnegative()"
      {:type, _, :float, _} -> "z.number()"
      {:type, _, :boolean, _} -> "z.boolean()"
      {:type, _, :atom, _} -> "z.string()"
      {:type, _, :list, [inner]} -> "z.array(#{elixir_type_to_zod(inner)})"
      {:type, _, :map, _} -> "z.record(z.unknown())"
      {:remote_type, _, [{:atom, _, String}, {:atom, _, :t}, _]} -> "z.string()"
      _ -> "z.unknown()"
    end
  end

  # Private Functions - Package Files Generation

  defp generate_package_json(opts) do
    """
    {
      "name": "#{opts.package_name}",
      "version": "#{opts.version}",
      "description": "TypeScript client for the Prismatic API",
      "main": "dist/index.js",
      "module": "dist/index.mjs",
      "types": "dist/index.d.ts",
      "exports": {
        ".": {
          "import": "./dist/index.mjs",
          "require": "./dist/index.js",
          "types": "./dist/index.d.ts"
        }
      },
      "files": [
        "dist",
        "src"
      ],
      "scripts": {
        "build": "tsup src/index.ts --format cjs,esm --dts",
        "lint": "eslint src/",
        "test": "vitest",
        "prepublishOnly": "npm run build"
      },
      "keywords": [
        "prismatic",
        "api",
        "client",
        "sdk",
        "typescript"
      ],
      "author": "Prismatic Platform",
      "license": "MIT",
      "repository": {
        "type": "git",
        "url": "https://github.com/prismatic-platform/prismatic-api-client"
      },
      "devDependencies": {
        "@types/node": "^20.0.0",
        "tsup": "^8.0.0",
        "typescript": "^5.3.0",
        "vitest": "^1.0.0"
      },
      "peerDependencies": {
        "zod": "^3.22.0"
      },
      "peerDependenciesMeta": {
        "zod": {
          "optional": true
        }
      }
    }
    """
  end

  defp generate_tsconfig do
    """
    {
      "compilerOptions": {
        "target": "ES2020",
        "module": "ESNext",
        "lib": ["ES2020", "DOM"],
        "declaration": true,
        "strict": true,
        "noImplicitAny": true,
        "strictNullChecks": true,
        "noImplicitThis": true,
        "alwaysStrict": true,
        "noUnusedLocals": true,
        "noUnusedParameters": true,
        "noImplicitReturns": true,
        "noFallthroughCasesInSwitch": true,
        "moduleResolution": "node",
        "esModuleInterop": true,
        "skipLibCheck": true,
        "forceConsistentCasingInFileNames": true,
        "outDir": "./dist",
        "rootDir": "./src"
      },
      "include": ["src/**/*"],
      "exclude": ["node_modules", "dist"]
    }
    """
  end

  defp generate_readme(opts) do
    """
    # #{opts.package_name}

    TypeScript client for the Prismatic API.

    ## Installation

    ```bash
    npm install #{opts.package_name}
    # or
    yarn add #{opts.package_name}
    # or
    pnpm add #{opts.package_name}
    ```

    ## Quick Start

    ```typescript
    import { PrismaticClient } from '#{opts.package_name}';

    const client = new PrismaticClient({
      apiKey: 'prism_your_api_key_here',
      baseUrl: 'https://api.prismatic-prod.fly.dev',
    });

    // Make API calls
    const health = await client.get('/api/v1/health');
    console.log(health);
    ```

    ## Using Module Functions

    ```typescript
    import { setClient } from '#{opts.package_name}';
    import * as storage from '#{opts.package_name}/endpoints/storage';

    // Configure client
    setClient(new PrismaticClient({ apiKey: 'prism_xxx' }));

    // Use typed endpoint functions
    const adapters = await storage.listAdapterNames();
    ```

    ## Error Handling

    ```typescript
    import { ApiError, ValidationError, NetworkError } from '#{opts.package_name}';

    try {
      const result = await client.get('/api/v1/resource');
    } catch (error) {
      if (error instanceof ValidationError) {
        console.log('Validation errors:', error.details);
      } else if (error instanceof ApiError) {
        console.log('API error:', error.code, error.message);
      } else if (error instanceof NetworkError) {
        console.log('Network error:', error.message);
      }
    }
    ```

    ## Configuration

    ```typescript
    const client = new PrismaticClient({
      baseUrl: 'https://api.prismatic-prod.fly.dev',  // API base URL
      apiKey: 'prism_xxx',                        // API key
      timeout: 30000,                             // Request timeout (ms)
      debug: true,                                // Enable debug logging
      headers: {                                  // Custom headers
        'X-Custom-Header': 'value'
      }
    });
    ```

    ## License

    MIT
    """
  end

  # Private Functions - Bundle Generation

  defp generate_bundle_header do
    """
    /**
     * Prismatic API Client - Bundled Version
     *
     * Single-file TypeScript client for quick testing
     * Generated at: #{DateTime.utc_now() |> DateTime.to_iso8601()}
     */
    """
  end

  defp generate_bundled_endpoints(by_module) do
    by_module
    |> Enum.map(fn {module_name, endpoints} ->
      functions =
        endpoints
        |> Enum.map(&generate_endpoint_function/1)
        |> Enum.join("\n\n")

      "// #{to_pascal_case(module_name)} endpoints\n#{functions}"
    end)
    |> Enum.join("\n\n")
  end

  # Private Functions - Utilities

  defp to_pascal_case(string) do
    string
    |> to_string()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join("")
  end

  defp to_camel_case(string) do
    [first | rest] =
      string
      |> to_string()
      |> String.split("_")

    first <> Enum.map_join(rest, "", &String.capitalize/1)
  end
end
