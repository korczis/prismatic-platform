defmodule PrismaticWeb.ApiBaseController do
  @moduledoc """
  Base controller module providing standardized API patterns.

  Implements consistent patterns from visitor intelligence API:
  - Unified response structure
  - Standard pagination
  - Consistent error handling
  - Filtering and sorting helpers
  - Authentication helpers
  - Rate limiting support

  ## Usage

  ```elixir
  defmodule MyApiController do
    use PrismaticWeb.ApiBaseController

    def index(conn, params) do
      data = fetch_data()
      |> paginate(params)
      |> apply_filters(params)

      render_success(conn, data, %{total_count: count_all()})
    end
  end
  ```

  ## Pattern Source
  Extracted from PrismaticWeb.VisitorIntelligenceApiController
  ARCHER SUPREME Evolution - API standardization
  """

  defmacro __using__(_opts) do
    quote do
      use PrismaticWeb, :controller

      import Ecto.Query, only: [limit: 2, offset: 2, order_by: 2, where: 3]

      @api_version "1.0.0"
      @default_page_size 50
      @max_page_size 500

      # Response Helpers

      @doc """
      Renders a successful API response with standard structure.
      """
      @spec render_success(Plug.Conn.t(), term(), map()) :: Plug.Conn.t()
      def render_success(conn, data, meta \\ %{}) do
        response = %{
          data: data,
          meta: build_meta(meta),
          status: "success"
        }

        conn
        |> put_status(:ok)
        |> json(response)
      end

      @doc """
      Renders an error response with standard structure.
      """
      @spec render_error(Plug.Conn.t(), String.t(), integer(), term()) :: Plug.Conn.t()
      def render_error(conn, message, status_code \\ 400, details \\ nil) do
        response = %{
          error: %{
            message: message,
            code: error_code_from_status(status_code),
            details: details
          },
          meta: build_meta(),
          status: "error"
        }

        conn
        |> put_status(status_code)
        |> json(response)
      end

      @doc """
      Renders a paginated response with pagination metadata.
      """
      @spec render_paginated(Plug.Conn.t(), term(), map(), map()) :: Plug.Conn.t()
      def render_paginated(conn, data, page_info, additional_meta \\ %{}) do
        meta =
          Map.merge(
            %{
              page: page_info.page,
              page_size: page_info.page_size,
              total_pages: page_info.total_pages,
              total_count: page_info.total_count,
              has_next: page_info.has_next,
              has_prev: page_info.has_prev
            },
            additional_meta
          )

        render_success(conn, data, meta)
      end

      # Pagination Helpers

      @doc """
      Applies pagination to an Ecto query.
      """
      @spec paginate(Ecto.Query.t(), map()) :: Ecto.Query.t()
      def paginate(query, params) do
        page = get_page(params)
        page_size = get_page_size(params)

        query
        |> limit(^page_size)
        |> offset(^((page - 1) * page_size))
      end

      @doc """
      Calculates pagination info for a dataset.
      """
      @spec pagination_info(non_neg_integer(), map()) :: map()
      def pagination_info(total_count, params) do
        page = get_page(params)
        page_size = get_page_size(params)
        total_pages = ceil(total_count / page_size)

        %{
          page: page,
          page_size: page_size,
          total_count: total_count,
          total_pages: total_pages,
          has_next: page < total_pages,
          has_prev: page > 1
        }
      end

      # Sorting Helpers

      @doc """
      Applies sorting to a query based on params.
      """
      @spec apply_sorting(Ecto.Query.t(), map(), [String.t()]) :: Ecto.Query.t()
      def apply_sorting(query, params, allowed_fields) do
        sort_by = Map.get(params, "sort_by", "id")
        sort_order = Map.get(params, "sort_order", "asc")

        if sort_by in allowed_fields do
          order = if sort_order == "desc", do: :desc, else: :asc
          field = String.to_existing_atom(sort_by)
          order_by(query, [{^order, ^field}])
        else
          query
        end
      end

      # Filtering Helpers

      @doc """
      Applies standard filters to a query.
      """
      @spec apply_filters(Ecto.Query.t(), map(), keyword()) :: Ecto.Query.t()
      def apply_filters(query, params, filter_specs) do
        Enum.reduce(filter_specs, query, fn {param_name, filter_fn}, acc_query ->
          if value = Map.get(params, param_name) do
            filter_fn.(acc_query, value)
          else
            acc_query
          end
        end)
      end

      @doc """
      Applies date range filtering to a query.
      """
      @spec apply_date_range(Ecto.Query.t(), map(), atom()) :: Ecto.Query.t()
      def apply_date_range(query, params, field \\ :inserted_at) do
        query
        |> apply_date_from(params["date_from"], field)
        |> apply_date_to(params["date_to"], field)
      end

      # Authentication Helpers

      @doc """
      Validates API key authentication.
      """
      @spec validate_api_key(Plug.Conn.t()) :: {:ok, map()} | {:error, String.t()}
      def validate_api_key(conn) do
        case get_req_header(conn, "x-api-key") do
          [key] -> validate_key(key)
          _ -> {:error, "Missing API key"}
        end
      end

      @doc """
      Ensures the request is authenticated.
      """
      @spec ensure_authenticated(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
      def ensure_authenticated(conn, _opts \\ []) do
        case validate_api_key(conn) do
          {:ok, client} ->
            assign(conn, :api_client, client)

          {:error, message} ->
            conn
            |> render_error(message, 401)
            |> halt()
        end
      end

      # Validation Helpers

      @doc """
      Validates required parameters are present.
      """
      @spec validate_required_params(map(), [String.t()]) :: :ok | {:error, String.t()}
      def validate_required_params(params, required_fields) do
        missing_fields =
          Enum.filter(required_fields, fn field -> is_nil(Map.get(params, field)) end)

        case missing_fields do
          [] ->
            :ok

          [_ | _] ->
            {:error, "Missing required fields: #{Enum.join(missing_fields, ", ")}"}
        end
      end

      @doc """
      Validates parameter types.
      """
      @spec validate_param_types(map(), keyword()) :: :ok | {:error, String.t()}
      def validate_param_types(params, type_specs) do
        errors =
          type_specs
          |> Enum.map(fn {field, type} ->
            validate_param_type(params[field], field, type)
          end)
          |> Enum.filter(&(&1 != :ok))

        case errors do
          [] -> :ok
          errors -> {:error, Enum.join(errors, ", ")}
        end
      end

      # Rate Limiting

      @doc """
      Checks rate limit for the current client.
      """
      @spec check_rate_limit(Plug.Conn.t(), pos_integer()) :: :ok | {:error, String.t()}
      def check_rate_limit(conn, limit \\ 1000) do
        client_id = get_client_identifier(conn)
        key = "rate_limit:#{client_id}"

        case Cachex.incr(:rate_limiter, key) do
          {:ok, count} when count <= limit ->
            :ok

          {:ok, count} ->
            {:error, "Rate limit exceeded: #{count}/#{limit}"}

          _ ->
            # Initialize with TTL of 1 minute
            Cachex.put(:rate_limiter, key, 1, ttl: to_timeout(minute: 1))
            :ok
        end
      end

      # Private Helpers

      defp build_meta(additional \\ %{}) do
        Map.merge(
          %{
            api_version: @api_version,
            timestamp: DateTime.to_iso8601(DateTime.utc_now()),
            request_id: generate_request_id()
          },
          additional
        )
      end

      defp get_page(params) do
        params
        |> Map.get("page", "1")
        |> String.to_integer()
        |> max(1)
      end

      defp get_page_size(params) do
        params
        |> Map.get("page_size", to_string(@default_page_size))
        |> String.to_integer()
        |> min(@max_page_size)
        |> max(1)
      end

      defp apply_date_from(query, nil, _field), do: query

      defp apply_date_from(query, date_string, field) do
        case DateTime.from_iso8601(date_string) do
          {:ok, datetime, _} ->
            where(query, [q], field(q, ^field) >= ^datetime)

          _ ->
            query
        end
      end

      defp apply_date_to(query, nil, _field), do: query

      defp apply_date_to(query, date_string, field) do
        case DateTime.from_iso8601(date_string) do
          {:ok, datetime, _} ->
            where(query, [q], field(q, ^field) <= ^datetime)

          _ ->
            query
        end
      end

      defp validate_key(key) do
        # This would typically check against a database or cache
        # For now, we'll use a simple validation
        if String.length(key) >= 32 do
          {:ok, %{id: key, name: "API Client"}}
        else
          {:error, "Invalid API key"}
        end
      end

      defp validate_param_type(nil, _field, _type), do: :ok

      defp validate_param_type(value, field, :integer) do
        case Integer.parse(value) do
          {_, ""} -> :ok
          _ -> "#{field} must be an integer"
        end
      end

      defp validate_param_type(value, field, :float) do
        case Float.parse(value) do
          {_, ""} -> :ok
          _ -> "#{field} must be a number"
        end
      end

      defp validate_param_type(value, field, :boolean) do
        if value in ["true", "false", "1", "0"] do
          :ok
        else
          "#{field} must be a boolean"
        end
      end

      defp validate_param_type(_value, _field, :string), do: :ok

      defp error_code_from_status(400), do: "BAD_REQUEST"
      defp error_code_from_status(401), do: "UNAUTHORIZED"
      defp error_code_from_status(403), do: "FORBIDDEN"
      defp error_code_from_status(404), do: "NOT_FOUND"
      defp error_code_from_status(422), do: "UNPROCESSABLE_ENTITY"
      defp error_code_from_status(429), do: "TOO_MANY_REQUESTS"
      defp error_code_from_status(500), do: "INTERNAL_SERVER_ERROR"
      defp error_code_from_status(_), do: "ERROR"

      defp generate_request_id do
        16
        |> :crypto.strong_rand_bytes()
        |> Base.encode16(case: :lower)
      end

      defp get_client_identifier(conn) do
        conn
        |> get_req_header("x-api-key")
        |> List.first()
        |> Kernel.||(&remote_ip(&1))
      end

      defp remote_ip(conn) do
        case get_req_header(conn, "x-forwarded-for") do
          [ip | _] -> ip
          _ -> to_string(:inet_parse.ntoa(conn.remote_ip))
        end
      end

      # Include guards
      defguard is_valid_uuid(value) when is_binary(value) and byte_size(value) == 36

      # Overrideable functions
      defoverridable render_success: 3,
                     render_error: 4,
                     validate_api_key: 1
    end
  end
end
