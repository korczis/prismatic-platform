defmodule Sparkline.Billing.Providers.LemonSqueezy do
  @moduledoc """
  LemonSqueezy payment provider implementation using the LemonSqueezy REST API v1.

  LemonSqueezy operates as a **Merchant of Record** (MoR), meaning they handle
  tax collection, compliance, and payment processing on behalf of the merchant.
  This fundamentally differs from Stripe/Dodo where the merchant is the seller.

  ## Key MoR Implications

  - **No direct payment method management** -- LemonSqueezy manages checkout and
    payment methods through their hosted checkout flow. `create_payment_method/2`
    and `delete_payment_method/1` return `{:error, :not_supported_merchant_of_record}`.
  - **Invoices are called "subscription invoices"** in LemonSqueezy's model and
    are generated automatically. We map LemonSqueezy orders to our invoice model.
  - **Refunds** go through the orders endpoint, not a separate refund resource.
  - **Checkout sessions** map to LemonSqueezy Checkouts (POST /v1/checkouts).
  - **Portal sessions** use the subscription's `urls.customer_portal` attribute.

  ## API Details

  - Base URL: `https://api.lemonsqueezy.com/v1/`
  - Auth: Bearer token in Authorization header
  - Format: JSON:API (`application/vnd.api+json`)
  - Rate limit: 60 requests/minute (handled with exponential backoff)
  - Webhook verification: HMAC-SHA256 using `X-Signature` header

  ## Configuration

      config :sparkline, :lemon_squeezy,
        api_key: System.get_env("LEMONSQUEEZY_API_KEY"),
        store_id: System.get_env("LEMONSQUEEZY_STORE_ID"),
        webhook_secret: System.get_env("LEMONSQUEEZY_WEBHOOK_SECRET")

  ## Telemetry Events

  All operations emit telemetry under `[:sparkline, :billing, :lemon_squeezy, *]`:
  - `[:sparkline, :billing, :lemon_squeezy, :api_request]` -- every API call
  - `[:sparkline, :billing, :lemon_squeezy, :webhook]` -- webhook processing
  - `[:sparkline, :billing, :lemon_squeezy, :error]` -- API/processing errors
  """

  @behaviour Sparkline.Billing.Provider

  import Ecto.Query, warn: false

  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Billing.{Invoice, PaymentMethod, Subscription}

  require Logger

  @base_url "https://api.lemonsqueezy.com/v1"
  @json_api_content_type "application/vnd.api+json"
  @default_timeout 30_000
  @max_retries 3
  @base_backoff_ms 1_000

  # ---------------------------------------------------------------------------
  # Configuration helpers
  # ---------------------------------------------------------------------------

  @spec config() :: keyword()
  defp config do
    Application.get_env(:sparkline, :lemon_squeezy, [])
  end

  @spec api_key() :: String.t()
  defp api_key do
    config() |> Keyword.fetch!(:api_key)
  end

  @spec store_id() :: String.t()
  defp store_id do
    config() |> Keyword.fetch!(:store_id)
  end

  @spec webhook_secret() :: String.t()
  defp webhook_secret do
    config() |> Keyword.fetch!(:webhook_secret)
  end

  # ---------------------------------------------------------------------------
  # HTTP client (private)
  # ---------------------------------------------------------------------------

  @spec api_request(atom(), String.t(), map() | nil, keyword()) ::
          {:ok, map()} | {:error, term()}
  defp api_request(method, path, body \\ nil, opts \\ []) do
    url = "#{@base_url}/#{String.trim_leading(path, "/")}"
    start_time = System.monotonic_time(:millisecond)

    result = do_api_request(method, url, body, opts, 0)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:sparkline, :billing, :lemon_squeezy, :api_request],
      %{duration_ms: duration_ms},
      %{method: method, path: path, result: elem(result, 0)}
    )

    result
  end

  @spec do_api_request(atom(), String.t(), map() | nil, keyword(), non_neg_integer()) ::
          {:ok, map()} | {:error, term()}
  defp do_api_request(method, url, body, opts, attempt) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    req_opts = [
      method: method,
      url: url,
      headers: build_headers(),
      receive_timeout: timeout,
      retry: false
    ]

    req_opts =
      if body do
        json_api_body = wrap_json_api(body)
        Keyword.put(req_opts, :json, json_api_body)
      else
        req_opts
      end

    case Req.request(req_opts) do
      {:ok, %Req.Response{status: 429} = resp} ->
        handle_rate_limit(method, url, body, opts, attempt, resp)

      {:ok, %Req.Response{status: status, body: resp_body}} when status in 200..299 ->
        {:ok, normalize_response(resp_body)}

      {:ok, %Req.Response{status: 204}} ->
        {:ok, %{}}

      {:ok, %Req.Response{status: status, body: resp_body}} ->
        error = parse_api_error(status, resp_body)

        :telemetry.execute(
          [:sparkline, :billing, :lemon_squeezy, :error],
          %{status: status},
          %{method: method, url: url, error: error}
        )

        {:error, error}

      {:error, reason} when attempt < @max_retries ->
        backoff = @base_backoff_ms * Integer.pow(2, attempt)

        Logger.warning(
          "LemonSqueezy API request failed, retrying in #{backoff}ms",
          attempt: attempt + 1,
          reason: inspect(reason)
        )

        receive do
        after
          backoff -> :ok
        end

        do_api_request(method, url, body, opts, attempt + 1)

      {:error, reason} ->
        {:error, %{code: "connection_error", message: inspect(reason)}}
    end
  end

  @spec handle_rate_limit(
          atom(),
          String.t(),
          map() | nil,
          keyword(),
          non_neg_integer(),
          Req.Response.t()
        ) ::
          {:ok, map()} | {:error, term()}
  defp handle_rate_limit(method, url, body, opts, attempt, resp) do
    if attempt >= @max_retries do
      {:error,
       %{code: "rate_limited", message: "Rate limit exceeded after #{@max_retries} retries"}}
    else
      retry_after =
        case Req.Response.get_header(resp, "retry-after") do
          [seconds | _] -> String.to_integer(seconds) * 1_000
          _ -> @base_backoff_ms * Integer.pow(2, attempt)
        end

      Logger.warning(
        "LemonSqueezy rate limited, retrying in #{retry_after}ms",
        attempt: attempt + 1
      )

      receive do
      after
        retry_after -> :ok
      end

      do_api_request(method, url, body, opts, attempt + 1)
    end
  end

  @spec build_headers() :: [{String.t(), String.t()}]
  defp build_headers do
    [
      {"Authorization", "Bearer #{api_key()}"},
      {"Accept", @json_api_content_type},
      {"Content-Type", @json_api_content_type},
      {"User-Agent", "Sparkline/1.0 (Elixir)"}
    ]
  end

  @spec wrap_json_api(map()) :: map()
  defp wrap_json_api(%{data: _} = already_wrapped), do: already_wrapped
  defp wrap_json_api(body), do: %{data: body}

  @spec normalize_response(map() | binary()) :: map()
  defp normalize_response(%{"data" => %{"id" => id, "attributes" => attrs} = data}) do
    relationships =
      case data do
        %{"relationships" => rels} -> %{"relationships" => rels}
        _ -> %{}
      end

    Map.merge(attrs, %{"id" => id})
    |> Map.merge(relationships)
  end

  defp normalize_response(%{"data" => items}) when is_list(items) do
    %{"data" => Enum.map(items, &normalize_response(%{"data" => &1}))}
  end

  defp normalize_response(other) when is_map(other), do: other
  defp normalize_response(other) when is_binary(other), do: %{"raw" => other}

  @spec parse_api_error(integer(), map() | binary()) :: map()
  defp parse_api_error(status, %{"errors" => [first_error | _]}) do
    %{
      code: first_error["code"] || "api_error",
      message: first_error["detail"] || first_error["title"] || "API error",
      status: status,
      details: first_error
    }
  end

  defp parse_api_error(status, %{"errors" => []}) do
    %{code: "api_error", message: "Unknown API error", status: status}
  end

  defp parse_api_error(status, body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> parse_api_error(status, decoded)
      _ -> %{code: "parse_error", message: body, status: status}
    end
  end

  defp parse_api_error(status, body) do
    %{code: "api_error", message: inspect(body), status: status}
  end

  # ---------------------------------------------------------------------------
  # Subscription Management
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_subscription(Workspace.t(), String.t(), String.t()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def create_subscription(%Workspace{} = workspace, plan_id, _payment_method_id) do
    body = %{
      type: "subscriptions",
      attributes: %{
        store_id: String.to_integer(store_id()),
        variant_id: String.to_integer(plan_id),
        custom_data: %{
          workspace_id: workspace.id
        }
      }
    }

    case api_request(:post, "subscriptions", body) do
      {:ok, attrs} ->
        persist_subscription_from_api(workspace, attrs, plan_id)

      {:error, reason} ->
        Logger.error("LemonSqueezy create_subscription failed",
          workspace_id: workspace.id,
          plan_id: plan_id,
          error: inspect(reason)
        )

        {:error, reason}
    end
  end

  @impl true
  @spec update_subscription(Subscription.t(), String.t()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def update_subscription(%Subscription{} = subscription, new_plan_id) do
    body = %{
      type: "subscriptions",
      id: subscription.external_id,
      attributes: %{
        variant_id: String.to_integer(new_plan_id),
        proration: "immediate"
      }
    }

    case api_request(:patch, "subscriptions/#{subscription.external_id}", body) do
      {:ok, attrs} ->
        subscription
        |> Subscription.changeset(%{
          plan_id: new_plan_id,
          amount: parse_price(attrs),
          metadata:
            Map.merge(subscription.metadata, %{
              "variant_id" => to_string(attrs["variant_id"]),
              "last_updated" => DateTime.to_iso8601(DateTime.utc_now())
            })
        })
        |> Repo.update()

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec cancel_subscription(Subscription.t(), boolean()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def cancel_subscription(%Subscription{} = subscription, immediate) do
    if immediate do
      body = %{
        type: "subscriptions",
        id: subscription.external_id,
        attributes: %{cancelled: true}
      }

      case api_request(:patch, "subscriptions/#{subscription.external_id}", body) do
        {:ok, _attrs} ->
          subscription
          |> Subscription.changeset(%{
            status: "canceled",
            canceled_at: DateTime.utc_now()
          })
          |> Repo.update()

        {:error, reason} ->
          {:error, reason}
      end
    else
      case api_request(:delete, "subscriptions/#{subscription.external_id}") do
        {:ok, _} ->
          subscription
          |> Subscription.changeset(%{
            cancel_at_period_end: true,
            canceled_at: DateTime.utc_now()
          })
          |> Repo.update()

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @impl true
  @spec reactivate_subscription(Subscription.t()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def reactivate_subscription(%Subscription{} = subscription) do
    body = %{
      type: "subscriptions",
      id: subscription.external_id,
      attributes: %{cancelled: false}
    }

    case api_request(:patch, "subscriptions/#{subscription.external_id}", body) do
      {:ok, _attrs} ->
        subscription
        |> Subscription.changeset(%{
          status: "active",
          cancel_at_period_end: false,
          canceled_at: nil
        })
        |> Repo.update()

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec pause_subscription(Subscription.t()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def pause_subscription(%Subscription{} = subscription) do
    body = %{
      type: "subscriptions",
      id: subscription.external_id,
      attributes: %{
        pause: %{mode: "void"}
      }
    }

    case api_request(:patch, "subscriptions/#{subscription.external_id}", body) do
      {:ok, _attrs} ->
        subscription
        |> Subscription.changeset(%{
          metadata: Map.put(subscription.metadata, "paused", true)
        })
        |> Repo.update()

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec resume_subscription(Subscription.t()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def resume_subscription(%Subscription{} = subscription) do
    body = %{
      type: "subscriptions",
      id: subscription.external_id,
      attributes: %{
        pause: nil
      }
    }

    case api_request(:patch, "subscriptions/#{subscription.external_id}", body) do
      {:ok, _attrs} ->
        subscription
        |> Subscription.changeset(%{
          status: "active",
          metadata: Map.delete(subscription.metadata, "paused")
        })
        |> Repo.update()

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Payment Method Management
  # LemonSqueezy is a Merchant of Record -- payment methods are managed
  # entirely through LemonSqueezy's hosted checkout flow.
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_payment_method(Workspace.t(), map()) ::
          {:ok, PaymentMethod.t()} | {:error, term()}
  def create_payment_method(%Workspace{} = _workspace, _payment_details) do
    {:error, :not_supported_merchant_of_record}
  end

  @impl true
  @spec delete_payment_method(PaymentMethod.t()) ::
          {:ok, PaymentMethod.t()} | {:error, term()}
  def delete_payment_method(%PaymentMethod{} = _payment_method) do
    {:error, :not_supported_merchant_of_record}
  end

  @impl true
  @spec set_default_payment_method(Workspace.t(), PaymentMethod.t()) ::
          {:ok, PaymentMethod.t()} | {:error, term()}
  def set_default_payment_method(%Workspace{} = _workspace, %PaymentMethod{} = _payment_method) do
    {:error, :not_supported_merchant_of_record}
  end

  @impl true
  @spec list_payment_methods(Workspace.t()) ::
          {:ok, list(PaymentMethod.t())} | {:error, term()}
  def list_payment_methods(%Workspace{} = _workspace) do
    {:ok, []}
  end

  # ---------------------------------------------------------------------------
  # Invoice Management
  # LemonSqueezy uses "subscription-invoices" and "orders" instead of
  # standalone invoices. We map their orders to our Invoice schema.
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_invoice(Workspace.t(), list(map())) :: {:ok, map()} | {:error, term()}
  def create_invoice(%Workspace{} = _workspace, _line_items) do
    {:error, :not_supported_merchant_of_record}
  end

  @impl true
  @spec retrieve_invoice(String.t()) :: {:ok, map()} | {:error, term()}
  def retrieve_invoice(invoice_id) do
    case api_request(:get, "subscription-invoices/#{invoice_id}") do
      {:ok, attrs} ->
        {:ok, map_ls_invoice_to_local(attrs)}

      {:error, %{status: 404}} ->
        case api_request(:get, "orders/#{invoice_id}") do
          {:ok, attrs} -> {:ok, map_ls_order_to_invoice(attrs)}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec list_invoices(Workspace.t(), DateTime.t(), DateTime.t()) ::
          {:ok, list(map())} | {:error, term()}
  def list_invoices(%Workspace{} = workspace, start_date, end_date) do
    customer_id = workspace.metadata["lemon_squeezy_customer_id"]

    if is_nil(customer_id) do
      invoices =
        Repo.all(
          from(i in Invoice,
            where: i.workspace_id == ^workspace.id,
            where: i.inserted_at >= ^start_date,
            where: i.inserted_at <= ^end_date,
            order_by: [desc: i.inserted_at],
            limit: 1000
          )
        )

      {:ok, invoices}
    else
      path =
        "subscription-invoices?filter[store_id]=#{store_id()}" <>
          "&filter[created_at_start]=#{DateTime.to_iso8601(start_date)}" <>
          "&filter[created_at_end]=#{DateTime.to_iso8601(end_date)}"

      case api_request(:get, path) do
        {:ok, %{"data" => items}} ->
          invoices = Enum.map(items, &map_ls_invoice_to_local/1)
          {:ok, invoices}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @impl true
  @spec void_invoice(String.t()) :: {:ok, map()} | {:error, term()}
  def void_invoice(_invoice_id) do
    {:error, :not_supported_merchant_of_record}
  end

  # ---------------------------------------------------------------------------
  # Payment Processing
  # LemonSqueezy handles payments as Merchant of Record.
  # ---------------------------------------------------------------------------

  @impl true
  @spec charge_payment_method(PaymentMethod.t(), Decimal.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def charge_payment_method(%PaymentMethod{} = _payment_method, _amount, _currency, _description) do
    {:error, :not_supported_merchant_of_record}
  end

  @impl true
  @spec refund_charge(String.t(), Decimal.t() | nil, String.t() | nil) ::
          {:ok, map()} | {:error, term()}
  def refund_charge(order_id, _amount, _reason) do
    case api_request(:post, "orders/#{order_id}/refund") do
      {:ok, attrs} ->
        {:ok,
         %{
           id: attrs["id"],
           order_id: order_id,
           status: attrs["status"] || "refunded",
           refunded_at: DateTime.utc_now()
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec list_payments(Workspace.t(), DateTime.t(), DateTime.t()) ::
          {:ok, list(map())} | {:error, term()}
  def list_payments(%Workspace{} = workspace, _start_date, _end_date) do
    customer_id = workspace.metadata["lemon_squeezy_customer_id"]

    if is_nil(customer_id) do
      {:ok, []}
    else
      email = get_workspace_email(workspace)
      path = "orders?filter[store_id]=#{store_id()}&filter[user_email]=#{email}"

      case api_request(:get, path) do
        {:ok, %{"data" => items}} ->
          orders =
            Enum.map(items, fn item ->
              %{
                id: item["id"],
                status: item["status"],
                total: item["total"],
                currency: item["currency"],
                created_at: item["created_at"]
              }
            end)

          {:ok, orders}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Webhook Processing
  # ---------------------------------------------------------------------------

  @impl true
  @spec process_webhook(map() | binary(), String.t() | nil) :: {:ok, map()} | {:error, term()}
  def process_webhook(payload, signature) do
    raw_body =
      case payload do
        binary when is_binary(binary) -> binary
        map when is_map(map) -> Jason.encode!(map)
      end

    :telemetry.execute(
      [:sparkline, :billing, :lemon_squeezy, :webhook],
      %{received_at: System.monotonic_time(:millisecond)},
      %{event_name: get_in_payload(payload, ["meta", "event_name"])}
    )

    with :ok <- verify_webhook_signature(raw_body, signature) do
      decoded =
        case payload do
          binary when is_binary(binary) -> Jason.decode!(binary)
          map when is_map(map) -> map
        end

      process_webhook_event(decoded)
    end
  end

  @impl true
  @spec verify_webhook_signature(binary(), String.t()) :: :ok | {:error, :invalid_signature}
  def verify_webhook_signature(payload, signature)
      when is_binary(payload) and is_binary(signature) do
    secret = webhook_secret()
    computed = :crypto.mac(:hmac, :sha256, secret, payload) |> Base.encode16(case: :lower)

    if Plug.Crypto.secure_compare(computed, String.downcase(signature)) do
      :ok
    else
      Logger.warning("LemonSqueezy webhook signature mismatch",
        expected_prefix: String.slice(computed, 0, 8) <> "...",
        received_prefix: String.slice(signature, 0, 8) <> "..."
      )

      {:error, :invalid_signature}
    end
  end

  def verify_webhook_signature(_payload, _signature), do: {:error, :invalid_signature}

  # ---------------------------------------------------------------------------
  # Customer Management
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_customer(Workspace.t()) :: {:ok, map()} | {:error, term()}
  def create_customer(%Workspace{} = workspace) do
    email = get_workspace_email(workspace)

    body = %{
      type: "customers",
      attributes: %{
        name: workspace.name,
        email: email,
        store_id: String.to_integer(store_id())
      }
    }

    case api_request(:post, "customers", body) do
      {:ok, attrs} ->
        customer = %{
          id: attrs["id"],
          workspace_id: workspace.id,
          email: attrs["email"],
          name: attrs["name"],
          created_at: attrs["created_at"]
        }

        {:ok, customer}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec update_customer(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def update_customer(customer_id, updates) do
    body = %{
      type: "customers",
      id: customer_id,
      attributes: updates
    }

    case api_request(:patch, "customers/#{customer_id}", body) do
      {:ok, attrs} ->
        {:ok, Map.merge(%{id: customer_id}, attrs)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec delete_customer(String.t()) :: {:ok, map()} | {:error, term()}
  def delete_customer(_customer_id) do
    {:error, :not_supported_merchant_of_record}
  end

  # ---------------------------------------------------------------------------
  # Usage Reporting
  # ---------------------------------------------------------------------------

  @impl true
  @spec report_usage(Subscription.t(), map()) :: {:ok, map()} | {:error, term()}
  def report_usage(%Subscription{} = subscription, usage_data) do
    subscription_item_id =
      subscription.metadata["subscription_item_id"] ||
        subscription.metadata["ls_subscription_item_id"]

    if is_nil(subscription_item_id) do
      {:error, :missing_subscription_item_id}
    else
      body = %{
        type: "usage-records",
        attributes: %{
          subscription_item_id: String.to_integer(subscription_item_id),
          quantity: usage_data["quantity"] || Map.get(usage_data, :quantity, 1)
        }
      }

      case api_request(:post, "usage-records", body) do
        {:ok, attrs} ->
          {:ok,
           %{
             id: attrs["id"],
             subscription_id: subscription.id,
             subscription_item_id: subscription_item_id,
             quantity: attrs["quantity"],
             reported_at: DateTime.utc_now()
           }}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @impl true
  @spec get_usage_records(Subscription.t(), DateTime.t(), DateTime.t()) ::
          {:ok, list(map())} | {:error, term()}
  def get_usage_records(%Subscription{} = subscription, _start_date, _end_date) do
    subscription_item_id =
      subscription.metadata["subscription_item_id"] ||
        subscription.metadata["ls_subscription_item_id"]

    if is_nil(subscription_item_id) do
      {:ok, []}
    else
      path = "usage-records?filter[subscription_item_id]=#{subscription_item_id}"

      case api_request(:get, path) do
        {:ok, %{"data" => items}} ->
          records =
            Enum.map(items, fn item ->
              %{
                id: item["id"],
                quantity: item["quantity"],
                created_at: item["created_at"]
              }
            end)

          {:ok, records}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Plan Management
  # LemonSqueezy uses Products + Variants (variants are the "plans"/prices).
  # ---------------------------------------------------------------------------

  @impl true
  @spec list_plans() :: {:ok, list(map())} | {:error, term()}
  def list_plans do
    path = "variants?filter[store_id]=#{store_id()}"

    case api_request(:get, path) do
      {:ok, %{"data" => items}} ->
        plans =
          Enum.map(items, fn item ->
            %{
              id: to_string(item["id"]),
              name: item["name"],
              amount: parse_price(item),
              currency: "USD",
              interval: item["interval"] || "month",
              description: item["description"],
              is_subscription: item["is_subscription"],
              sort: item["sort"]
            }
          end)

        {:ok, plans}

      {:ok, _} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec get_plan(String.t()) :: {:ok, map()} | {:error, term()}
  def get_plan(plan_id) do
    case api_request(:get, "variants/#{plan_id}") do
      {:ok, attrs} ->
        plan = %{
          id: to_string(attrs["id"]),
          name: attrs["name"],
          amount: parse_price(attrs),
          currency: "USD",
          interval: attrs["interval"] || "month",
          description: attrs["description"],
          is_subscription: attrs["is_subscription"]
        }

        {:ok, plan}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Checkout Sessions
  # LemonSqueezy Checkouts: POST /v1/checkouts
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_checkout_session(Workspace.t(), String.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def create_checkout_session(%Workspace{} = workspace, plan_id, success_url, cancel_url) do
    email = get_workspace_email(workspace)

    body = %{
      type: "checkouts",
      attributes: %{
        checkout_data: %{
          email: email,
          custom: %{
            workspace_id: workspace.id
          }
        },
        product_options: %{
          redirect_url: success_url
        },
        checkout_options: %{
          embed: false
        },
        expires_at:
          DateTime.utc_now()
          |> DateTime.add(3600, :second)
          |> DateTime.to_iso8601()
      },
      relationships: %{
        store: %{data: %{type: "stores", id: store_id()}},
        variant: %{data: %{type: "variants", id: plan_id}}
      }
    }

    _ = cancel_url

    case api_request(:post, "checkouts", body) do
      {:ok, attrs} ->
        checkout = %{
          id: attrs["id"],
          workspace_id: workspace.id,
          plan_id: plan_id,
          success_url: success_url,
          cancel_url: cancel_url,
          url: attrs["url"],
          expires_at: attrs["expires_at"],
          created_at: attrs["created_at"] || DateTime.to_iso8601(DateTime.utc_now())
        }

        {:ok, checkout}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec retrieve_checkout_session(String.t()) :: {:ok, map()} | {:error, term()}
  def retrieve_checkout_session(session_id) do
    case api_request(:get, "checkouts/#{session_id}") do
      {:ok, attrs} ->
        {:ok,
         %{
           id: attrs["id"],
           url: attrs["url"],
           expires_at: attrs["expires_at"],
           created_at: attrs["created_at"]
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Portal Sessions
  # LemonSqueezy provides customer portal URLs on subscription objects.
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_portal_session(Workspace.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def create_portal_session(%Workspace{} = workspace, return_url) do
    subscription =
      Repo.one(
        from(s in Subscription,
          where: s.workspace_id == ^workspace.id,
          where: s.status == "active",
          order_by: [desc: s.inserted_at],
          limit: 1
        )
      )

    if is_nil(subscription) || is_nil(subscription.external_id) do
      {:error, :no_active_subscription}
    else
      case api_request(:get, "subscriptions/#{subscription.external_id}") do
        {:ok, attrs} ->
          urls = attrs["urls"] || %{}
          portal_url = urls["customer_portal"] || urls["update_payment_method"]

          if portal_url do
            {:ok,
             %{
               id: "portal_ls_#{subscription.external_id}",
               workspace_id: workspace.id,
               return_url: return_url,
               url: portal_url,
               created_at: DateTime.utc_now()
             }}
          else
            {:error, :portal_url_not_available}
          end

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Webhook event handlers (private)
  # ---------------------------------------------------------------------------

  @spec process_webhook_event(map()) :: {:ok, map()} | {:error, term()}
  defp process_webhook_event(%{"meta" => %{"event_name" => event_type}} = payload) do
    Logger.info("Processing LemonSqueezy webhook",
      event_type: event_type,
      custom_data: get_in(payload, ["meta", "custom_data"])
    )

    case event_type do
      "subscription_created" ->
        handle_subscription_created(payload)

      "subscription_updated" ->
        handle_subscription_updated(payload)

      "subscription_cancelled" ->
        handle_subscription_cancelled(payload)

      "subscription_resumed" ->
        handle_subscription_resumed(payload)

      "subscription_expired" ->
        handle_subscription_expired(payload)

      "subscription_paused" ->
        handle_subscription_paused(payload)

      "subscription_unpaused" ->
        handle_subscription_unpaused(payload)

      "subscription_payment_success" ->
        handle_payment_success(payload)

      "subscription_payment_failed" ->
        handle_payment_failed(payload)

      "subscription_payment_recovered" ->
        handle_payment_recovered(payload)

      "order_created" ->
        handle_order_created(payload)

      "order_refunded" ->
        handle_order_refunded(payload)

      "license_key_created" ->
        {:ok, %{processed: true, event_type: event_type}}

      _ ->
        Logger.info("Unhandled LemonSqueezy webhook event: #{event_type}")
        {:ok, %{processed: false, event_type: event_type}}
    end
  end

  defp process_webhook_event(payload) do
    Logger.warning("LemonSqueezy webhook missing meta.event_name",
      payload_keys: if(is_map(payload), do: Map.keys(payload), else: [])
    )

    {:error, :invalid_webhook_format}
  end

  defp handle_subscription_created(payload) do
    attrs = get_in(payload, ["data", "attributes"]) || %{}
    sub_id = get_in(payload, ["data", "id"])
    workspace_id = get_in(payload, ["meta", "custom_data", "workspace_id"])

    if workspace_id do
      case Repo.get(Workspace, workspace_id) do
        nil ->
          Logger.error("Workspace not found for subscription webhook",
            workspace_id: workspace_id,
            subscription_id: sub_id
          )

          {:error, :workspace_not_found}

        workspace ->
          case persist_subscription_from_api(
                 workspace,
                 Map.put(attrs, "id", sub_id),
                 attrs["variant_id"]
               ) do
            {:ok, sub} ->
              {:ok,
               %{processed: true, event_type: "subscription_created", subscription_id: sub.id}}

            error ->
              error
          end
      end
    else
      {:ok, %{processed: true, event_type: "subscription_created", note: "no_workspace_id"}}
    end
  end

  defp handle_subscription_updated(payload) do
    sub_id = to_string(get_in(payload, ["data", "id"]))
    attrs = get_in(payload, ["data", "attributes"]) || %{}

    case Repo.get_by(Subscription, external_id: sub_id) do
      nil ->
        {:ok,
         %{
           processed: true,
           event_type: "subscription_updated",
           note: "subscription_not_found"
         }}

      subscription ->
        status = map_ls_status(attrs["status"])

        changes = %{
          status: status,
          amount: parse_price(attrs),
          current_period_end: parse_datetime(attrs["renews_at"]),
          metadata:
            Map.merge(subscription.metadata, %{
              "ls_status" => attrs["status"],
              "ls_status_formatted" => attrs["status_formatted"]
            })
        }

        case subscription |> Subscription.changeset(changes) |> Repo.update() do
          {:ok, _} -> {:ok, %{processed: true, event_type: "subscription_updated"}}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  defp handle_subscription_cancelled(payload) do
    sub_id = to_string(get_in(payload, ["data", "id"]))
    attrs = get_in(payload, ["data", "attributes"]) || %{}

    case Repo.get_by(Subscription, external_id: sub_id) do
      nil ->
        {:ok, %{processed: true, event_type: "subscription_cancelled", note: "not_found"}}

      subscription ->
        ends_at = parse_datetime(attrs["ends_at"])

        case subscription
             |> Subscription.changeset(%{
               status: "canceled",
               canceled_at: DateTime.utc_now(),
               current_period_end: ends_at
             })
             |> Repo.update() do
          {:ok, _} -> {:ok, %{processed: true, event_type: "subscription_cancelled"}}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  defp handle_subscription_resumed(payload) do
    sub_id = to_string(get_in(payload, ["data", "id"]))

    case Repo.get_by(Subscription, external_id: sub_id) do
      nil ->
        {:ok, %{processed: true, event_type: "subscription_resumed", note: "not_found"}}

      subscription ->
        case subscription
             |> Subscription.changeset(%{
               status: "active",
               canceled_at: nil,
               cancel_at_period_end: false,
               metadata: Map.delete(subscription.metadata, "paused")
             })
             |> Repo.update() do
          {:ok, _} -> {:ok, %{processed: true, event_type: "subscription_resumed"}}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  defp handle_subscription_expired(payload) do
    sub_id = to_string(get_in(payload, ["data", "id"]))

    case Repo.get_by(Subscription, external_id: sub_id) do
      nil ->
        {:ok, %{processed: true, event_type: "subscription_expired", note: "not_found"}}

      subscription ->
        case subscription
             |> Subscription.changeset(%{status: "canceled"})
             |> Repo.update() do
          {:ok, _} -> {:ok, %{processed: true, event_type: "subscription_expired"}}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  defp handle_subscription_paused(payload) do
    sub_id = to_string(get_in(payload, ["data", "id"]))

    case Repo.get_by(Subscription, external_id: sub_id) do
      nil ->
        {:ok, %{processed: true, event_type: "subscription_paused", note: "not_found"}}

      subscription ->
        case subscription
             |> Subscription.changeset(%{
               metadata: Map.put(subscription.metadata, "paused", true)
             })
             |> Repo.update() do
          {:ok, _} -> {:ok, %{processed: true, event_type: "subscription_paused"}}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  defp handle_subscription_unpaused(payload) do
    handle_subscription_resumed(payload)
  end

  defp handle_payment_success(payload) do
    sub_id = to_string(get_in(payload, ["data", "id"]))
    attrs = get_in(payload, ["data", "attributes"]) || %{}

    case Repo.get_by(Subscription, external_id: sub_id) do
      nil ->
        {:ok, %{processed: true, event_type: "subscription_payment_success", note: "not_found"}}

      subscription ->
        renews_at = parse_datetime(attrs["renews_at"])

        changes = %{
          status: "active",
          current_period_start: renews_at || subscription.current_period_start,
          current_period_end:
            case renews_at do
              nil -> subscription.current_period_end
              dt -> DateTime.add(dt, 30, :day)
            end
        }

        case subscription |> Subscription.changeset(changes) |> Repo.update() do
          {:ok, _} -> {:ok, %{processed: true, event_type: "subscription_payment_success"}}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  defp handle_payment_failed(payload) do
    sub_id = to_string(get_in(payload, ["data", "id"]))

    case Repo.get_by(Subscription, external_id: sub_id) do
      nil ->
        {:ok, %{processed: true, event_type: "subscription_payment_failed", note: "not_found"}}

      subscription ->
        case subscription
             |> Subscription.changeset(%{status: "past_due"})
             |> Repo.update() do
          {:ok, _} -> {:ok, %{processed: true, event_type: "subscription_payment_failed"}}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  defp handle_payment_recovered(payload) do
    handle_payment_success(payload)
  end

  defp handle_order_created(payload) do
    attrs = get_in(payload, ["data", "attributes"]) || %{}
    order_id = get_in(payload, ["data", "id"])
    workspace_id = get_in(payload, ["meta", "custom_data", "workspace_id"])

    if workspace_id do
      invoice_attrs = %{
        workspace_id: workspace_id,
        external_id: to_string(order_id),
        invoice_number: "LS-#{order_id}",
        status: "paid",
        amount_due: parse_price(attrs) || Decimal.new(0),
        amount_paid: parse_price(attrs) || Decimal.new(0),
        amount_remaining: Decimal.new(0),
        currency: attrs["currency"] || "USD",
        paid_at: DateTime.utc_now(),
        receipt_url: get_in(attrs, ["urls", "receipt"]) || attrs["receipt_url"],
        metadata: %{
          "provider" => "lemon_squeezy",
          "order_id" => to_string(order_id),
          "ls_status" => attrs["status"]
        }
      }

      case %Invoice{} |> Invoice.changeset(invoice_attrs) |> Repo.insert() do
        {:ok, _invoice} ->
          {:ok, %{processed: true, event_type: "order_created"}}

        {:error, changeset} ->
          Logger.error("Failed to persist LemonSqueezy order as invoice",
            order_id: order_id,
            errors: inspect(changeset.errors)
          )

          {:ok, %{processed: true, event_type: "order_created", note: "persist_failed"}}
      end
    else
      {:ok, %{processed: true, event_type: "order_created", note: "no_workspace_id"}}
    end
  end

  defp handle_order_refunded(payload) do
    order_id = to_string(get_in(payload, ["data", "id"]))

    case Repo.get_by(Invoice, external_id: order_id) do
      nil ->
        {:ok, %{processed: true, event_type: "order_refunded", note: "not_found"}}

      invoice ->
        case invoice
             |> Invoice.changeset(%{
               status: "void",
               voided_at: DateTime.utc_now(),
               metadata: Map.put(invoice.metadata, "refunded", true)
             })
             |> Repo.update() do
          {:ok, _} -> {:ok, %{processed: true, event_type: "order_refunded"}}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  @spec persist_subscription_from_api(Workspace.t(), map(), String.t() | integer() | nil) ::
          {:ok, Subscription.t()} | {:error, term()}
  defp persist_subscription_from_api(%Workspace{} = workspace, attrs, plan_id) do
    sub_attrs = %{
      workspace_id: workspace.id,
      external_id: to_string(attrs["id"]),
      plan_id: normalize_plan_id(plan_id),
      status: map_ls_status(attrs["status"]),
      current_period_start: parse_datetime(attrs["created_at"]) || DateTime.utc_now(),
      current_period_end: parse_datetime(attrs["renews_at"]),
      trial_ends_at: parse_datetime(attrs["trial_ends_at"]),
      amount: parse_price(attrs),
      currency: "USD",
      interval: "month",
      interval_count: 1,
      metadata: %{
        "provider" => "lemon_squeezy",
        "store_id" => store_id(),
        "variant_id" => to_string(attrs["variant_id"] || plan_id),
        "ls_status" => attrs["status"],
        "ls_status_formatted" => attrs["status_formatted"],
        "product_id" => to_string(attrs["product_id"]),
        "order_id" => to_string(attrs["order_id"])
      }
    }

    %Subscription{}
    |> Subscription.changeset(sub_attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:status, :amount, :current_period_end, :metadata, :updated_at]},
      conflict_target: [:external_id]
    )
  end

  @spec map_ls_status(String.t() | nil) :: String.t()
  defp map_ls_status(nil), do: "active"
  defp map_ls_status("active"), do: "active"
  defp map_ls_status("on_trial"), do: "trialing"
  defp map_ls_status("past_due"), do: "past_due"
  defp map_ls_status("paused"), do: "active"
  defp map_ls_status("cancelled"), do: "canceled"
  defp map_ls_status("expired"), do: "canceled"
  defp map_ls_status("unpaid"), do: "unpaid"
  defp map_ls_status(_), do: "active"

  @spec normalize_plan_id(String.t() | integer() | nil) :: String.t()
  defp normalize_plan_id(nil), do: "basic"

  defp normalize_plan_id(plan_id) when is_integer(plan_id) do
    resolve_plan_id_from_variant(to_string(plan_id))
  end

  defp normalize_plan_id(plan_id) when is_binary(plan_id) do
    if plan_id in ["basic", "standard"] do
      plan_id
    else
      resolve_plan_id_from_variant(plan_id)
    end
  end

  @spec resolve_plan_id_from_variant(String.t()) :: String.t()
  defp resolve_plan_id_from_variant(variant_id) do
    environment = get_environment()

    case Sparkline.Billing.ProviderProductMapping.get_by_product_id(
           variant_id,
           "lemonsqueezy",
           environment
         ) do
      nil -> "basic"
      mapping -> map_package_to_plan_id(mapping.internal_package_id)
    end
  end

  @spec map_package_to_plan_id(String.t()) :: String.t()
  defp map_package_to_plan_id("starter"), do: "basic"
  defp map_package_to_plan_id("pro"), do: "standard"
  defp map_package_to_plan_id("enterprise"), do: "standard"
  defp map_package_to_plan_id("custom"), do: "standard"
  defp map_package_to_plan_id(_), do: "basic"

  @spec parse_price(map()) :: Decimal.t() | nil
  defp parse_price(%{"price" => price}) when is_integer(price) do
    Decimal.div(Decimal.new(price), 100)
  end

  defp parse_price(%{"total" => total}) when is_integer(total) do
    Decimal.div(Decimal.new(total), 100)
  end

  defp parse_price(%{"price" => price}) when is_binary(price) do
    case Decimal.parse(price) do
      {decimal, _} -> decimal
      :error -> Decimal.new(0)
    end
  end

  defp parse_price(_), do: nil

  @spec parse_datetime(String.t() | nil) :: DateTime.t() | nil
  defp parse_datetime(nil), do: nil

  defp parse_datetime(dt_string) when is_binary(dt_string) do
    case DateTime.from_iso8601(dt_string) do
      {:ok, dt, _offset} -> DateTime.truncate(dt, :second)
      _ -> nil
    end
  end

  defp parse_datetime(_), do: nil

  @spec get_workspace_email(Workspace.t()) :: String.t()
  defp get_workspace_email(%Workspace{} = workspace) do
    workspace.metadata["contact_email"] ||
      workspace.metadata["email"] ||
      "#{workspace.slug}@workspace.sparkline.local"
  end

  @spec get_environment() :: String.t()
  defp get_environment do
    case config()[:environment] do
      :production -> "production"
      :sandbox -> "sandbox"
      _ -> "test"
    end
  end

  @spec map_ls_invoice_to_local(map()) :: map()
  defp map_ls_invoice_to_local(attrs) do
    %{
      id: attrs["id"],
      external_id: to_string(attrs["id"]),
      status: if(attrs["status"] == "paid", do: "paid", else: "open"),
      amount_due: parse_price(attrs),
      currency: attrs["currency"] || "USD",
      created_at: attrs["created_at"],
      billing_reason: attrs["billing_reason"],
      invoice_url: get_in(attrs, ["urls", "invoice_url"])
    }
  end

  @spec map_ls_order_to_invoice(map()) :: map()
  defp map_ls_order_to_invoice(attrs) do
    %{
      id: attrs["id"],
      external_id: to_string(attrs["id"]),
      status: if(attrs["refunded"] == true, do: "void", else: "paid"),
      amount_due: parse_price(attrs),
      currency: attrs["currency"] || "USD",
      created_at: attrs["created_at"],
      receipt_url: get_in(attrs, ["urls", "receipt"])
    }
  end

  @spec get_in_payload(map() | binary(), list(String.t())) :: term()
  defp get_in_payload(payload, keys) when is_binary(payload) do
    case Jason.decode(payload) do
      {:ok, decoded} -> get_in(decoded, keys)
      _ -> nil
    end
  end

  defp get_in_payload(payload, keys) when is_map(payload), do: get_in(payload, keys)
  defp get_in_payload(_, _), do: nil
end
