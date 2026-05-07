defmodule Sparkline.Billing.Providers.Stripe do
  @moduledoc """
  Production Stripe payment provider implementation using stripity_stripe.

  All callbacks delegate to the Stripe API via `stripity_stripe ~> 3.2`,
  then persist successful results to the local database for offline queries
  and audit. Stripe errors are mapped to `{:error, term()}` tuples.

  ## Configuration

      config :sparkline, :stripe,
        api_key: System.get_env("STRIPE_API_KEY"),
        webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET"),
        publishable_key: System.get_env("STRIPE_PUBLISHABLE_KEY")

  ## Rate Limiting

  Stripe API rate-limit errors (HTTP 429) are caught and returned as
  `{:error, :rate_limited}`. Callers should implement exponential backoff.

  ## Telemetry

  Every billing operation emits a `[:sparkline, :billing, :stripe, <op>]`
  telemetry event with `%{duration: native_time}` measurements and
  `%{operation: atom, workspace_id: binary | nil}` metadata.
  """

  @behaviour Sparkline.Billing.Provider

  import Ecto.Query, warn: false

  alias Sparkline.Billing.{Invoice, PaymentMethod, Subscription}
  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace

  require Logger

  # ---------------------------------------------------------------------------
  # Configuration helpers
  # ---------------------------------------------------------------------------

  @spec stripe_config() :: keyword()
  defp stripe_config do
    Application.get_env(:sparkline, :stripe, [])
  end

  @spec api_key() :: String.t()
  defp api_key do
    stripe_config() |> Keyword.fetch!(:api_key)
  end

  @spec webhook_secret() :: String.t()
  defp webhook_secret do
    stripe_config() |> Keyword.fetch!(:webhook_secret)
  end

  @spec request_opts() :: keyword()
  defp request_opts do
    [api_key: api_key()]
  end

  @spec get_environment() :: String.t()
  defp get_environment do
    case stripe_config()[:environment] do
      :production -> "production"
      :sandbox -> "sandbox"
      _ -> "test"
    end
  end

  # ---------------------------------------------------------------------------
  # Telemetry helpers
  # ---------------------------------------------------------------------------

  @spec emit_telemetry(atom(), map(), (-> result)) :: result when result: var
  defp emit_telemetry(operation, meta, fun) do
    start = System.monotonic_time()

    try do
      result = fun.()

      :telemetry.execute(
        [:sparkline, :billing, :stripe, operation],
        %{duration: System.monotonic_time() - start},
        Map.merge(%{operation: operation, status: :ok}, meta)
      )

      result
    rescue
      e ->
        :telemetry.execute(
          [:sparkline, :billing, :stripe, operation],
          %{duration: System.monotonic_time() - start},
          Map.merge(%{operation: operation, status: :error, error: Exception.message(e)}, meta)
        )

        reraise e, __STACKTRACE__
    end
  end

  # ---------------------------------------------------------------------------
  # Error mapping
  #
  # We use `is_struct/2` guards instead of `%Stripe.Error{}` pattern matching
  # to avoid compile-time struct expansion issues in umbrella apps.
  # ---------------------------------------------------------------------------

  @spec map_stripe_error(term()) :: {:error, term()}
  defp map_stripe_error(err) when is_struct(err, Stripe.Error) do
    case err.code do
      :rate_limit_error ->
        Logger.warning("Stripe rate limit hit: #{err.message}")
        {:error, :rate_limited}

      :authentication_error ->
        Logger.error("Stripe authentication error: #{err.message}")
        {:error, :authentication_failed}

      :card_error ->
        Logger.info("Stripe card error: #{err.message}")
        {:error, {:card_error, err.user_message || err.message}}

      :invalid_request_error ->
        Logger.warning("Stripe invalid request: #{err.message}")
        {:error, {:invalid_request, err.message}}

      :not_found ->
        Logger.info("Stripe resource not found: #{err.message}")
        {:error, :not_found}

      code ->
        Logger.error("Stripe error [#{code}]: #{err.message}")
        {:error, {:stripe_error, code, err.message}}
    end
  end

  defp map_stripe_error(err) when is_struct(err, Stripe.ApiErrors) do
    Logger.error("Stripe API error: #{inspect(err)}")
    {:error, {:stripe_api_error, inspect(err)}}
  end

  defp map_stripe_error(other) do
    Logger.error("Unknown Stripe error: #{inspect(other)}")
    {:error, {:unknown_stripe_error, inspect(other)}}
  end

  # ---------------------------------------------------------------------------
  # Stripe customer ID resolution
  # ---------------------------------------------------------------------------

  @spec get_stripe_customer_id(Workspace.t()) :: String.t() | nil
  defp get_stripe_customer_id(%Workspace{metadata: metadata}) when is_map(metadata) do
    metadata["stripe_customer_id"]
  end

  defp get_stripe_customer_id(_workspace), do: nil

  @spec require_stripe_customer_id!(Workspace.t()) :: String.t()
  defp require_stripe_customer_id!(%Workspace{} = workspace) do
    case get_stripe_customer_id(workspace) do
      nil ->
        raise "Workspace #{workspace.id} has no stripe_customer_id in metadata. " <>
                "Call create_customer/1 first."

      id ->
        id
    end
  end

  # ---------------------------------------------------------------------------
  # Subscription Management
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_subscription(Workspace.t(), String.t(), String.t()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def create_subscription(%Workspace{} = workspace, plan_id, payment_method_id) do
    emit_telemetry(:create_subscription, %{workspace_id: workspace.id}, fn ->
      customer_id = require_stripe_customer_id!(workspace)

      params = %{
        customer: customer_id,
        items: [%{price: plan_id}],
        default_payment_method: payment_method_id,
        metadata: %{"workspace_id" => workspace.id}
      }

      case Stripe.Subscription.create(params, request_opts()) do
        {:ok, stripe_sub} ->
          attrs = %{
            workspace_id: workspace.id,
            external_id: stripe_sub.id,
            plan_id: plan_id,
            status: to_string(stripe_sub.status),
            current_period_start: unix_to_datetime(stripe_sub.current_period_start),
            current_period_end: unix_to_datetime(stripe_sub.current_period_end),
            cancel_at_period_end: stripe_sub.cancel_at_period_end,
            amount: resolve_plan_amount(plan_id),
            currency: stripe_sub.currency |> String.upcase(),
            interval: extract_interval(stripe_sub),
            interval_count: extract_interval_count(stripe_sub),
            metadata: %{
              "provider" => "stripe",
              "stripe_subscription_id" => stripe_sub.id,
              "payment_method_id" => payment_method_id
            }
          }

          %Subscription{}
          |> Subscription.changeset(attrs)
          |> Repo.insert()

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec update_subscription(Subscription.t(), String.t()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def update_subscription(%Subscription{} = subscription, new_plan_id) do
    emit_telemetry(:update_subscription, %{subscription_id: subscription.id}, fn ->
      case Stripe.Subscription.retrieve(subscription.external_id, %{}, request_opts()) do
        {:ok, stripe_sub} ->
          item_id = get_first_item_id(stripe_sub)

          update_params = %{
            items: [%{id: item_id, price: new_plan_id}],
            proration_behavior: "create_prorations"
          }

          case Stripe.Subscription.update(
                 subscription.external_id,
                 update_params,
                 request_opts()
               ) do
            {:ok, updated_sub} ->
              subscription
              |> Subscription.changeset(%{
                plan_id: new_plan_id,
                amount: resolve_plan_amount(new_plan_id),
                current_period_start: unix_to_datetime(updated_sub.current_period_start),
                current_period_end: unix_to_datetime(updated_sub.current_period_end),
                status: to_string(updated_sub.status)
              })
              |> Repo.update()

            {:error, err} ->
              map_stripe_error(err)
          end

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec cancel_subscription(Subscription.t(), boolean()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def cancel_subscription(%Subscription{} = subscription, immediate) do
    emit_telemetry(:cancel_subscription, %{subscription_id: subscription.id}, fn ->
      result =
        if immediate do
          Stripe.Request.new_request(request_opts())
          |> Stripe.Request.put_endpoint("/v1/subscriptions/#{subscription.external_id}")
          |> Stripe.Request.put_method(:delete)
          |> Stripe.Request.make_request()
        else
          Stripe.Subscription.update(
            subscription.external_id,
            %{cancel_at_period_end: true},
            request_opts()
          )
        end

      case result do
        {:ok, stripe_sub} ->
          attrs =
            if immediate do
              %{
                status: "canceled",
                canceled_at: unix_to_datetime(stripe_sub.canceled_at) || DateTime.utc_now()
              }
            else
              %{
                cancel_at_period_end: true,
                canceled_at: unix_to_datetime(stripe_sub.canceled_at) || DateTime.utc_now()
              }
            end

          subscription
          |> Subscription.changeset(attrs)
          |> Repo.update()

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec reactivate_subscription(Subscription.t()) ::
          {:ok, Subscription.t()} | {:error, term()}
  def reactivate_subscription(%Subscription{} = subscription) do
    emit_telemetry(:reactivate_subscription, %{subscription_id: subscription.id}, fn ->
      case Stripe.Subscription.update(
             subscription.external_id,
             %{cancel_at_period_end: false},
             request_opts()
           ) do
        {:ok, _stripe_sub} ->
          subscription
          |> Subscription.changeset(%{
            status: "active",
            cancel_at_period_end: false,
            canceled_at: nil
          })
          |> Repo.update()

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec pause_subscription(Subscription.t()) :: {:ok, Subscription.t()} | {:error, term()}
  def pause_subscription(%Subscription{} = subscription) do
    emit_telemetry(:pause_subscription, %{subscription_id: subscription.id}, fn ->
      case Stripe.Subscription.update(
             subscription.external_id,
             %{pause_collection: %{behavior: "void"}},
             request_opts()
           ) do
        {:ok, _stripe_sub} ->
          subscription
          |> Subscription.changeset(%{status: "paused"})
          |> Repo.update()

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec resume_subscription(Subscription.t()) :: {:ok, Subscription.t()} | {:error, term()}
  def resume_subscription(%Subscription{} = subscription) do
    emit_telemetry(:resume_subscription, %{subscription_id: subscription.id}, fn ->
      case Stripe.Subscription.update(
             subscription.external_id,
             %{pause_collection: ""},
             request_opts()
           ) do
        {:ok, _stripe_sub} ->
          subscription
          |> Subscription.changeset(%{status: "active"})
          |> Repo.update()

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Payment Method Management
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_payment_method(Workspace.t(), map()) ::
          {:ok, PaymentMethod.t()} | {:error, term()}
  def create_payment_method(%Workspace{} = workspace, payment_details) do
    emit_telemetry(:create_payment_method, %{workspace_id: workspace.id}, fn ->
      customer_id = require_stripe_customer_id!(workspace)
      stripe_pm_id = payment_details["stripe_payment_method_id"]

      case Stripe.PaymentMethod.attach(stripe_pm_id, %{customer: customer_id}, request_opts()) do
        {:ok, stripe_pm} ->
          card_data = extract_card_data(stripe_pm)
          billing_details = stripe_pm.billing_details || %{}

          attrs = %{
            workspace_id: workspace.id,
            external_id: stripe_pm.id,
            type: to_string(stripe_pm.type),
            status: "active",
            card_brand: Map.get(card_data, :brand),
            card_last4: Map.get(card_data, :last4),
            card_exp_month: Map.get(card_data, :exp_month),
            card_exp_year: Map.get(card_data, :exp_year),
            card_fingerprint: Map.get(card_data, :fingerprint),
            billing_name:
              get_in_map(billing_details, :name) || get_in_map(billing_details, "name"),
            billing_email:
              get_in_map(billing_details, :email) || get_in_map(billing_details, "email"),
            billing_phone:
              get_in_map(billing_details, :phone) || get_in_map(billing_details, "phone"),
            metadata: %{
              "provider" => "stripe",
              "stripe_payment_method_id" => stripe_pm.id
            }
          }

          %PaymentMethod{}
          |> PaymentMethod.changeset(attrs)
          |> Repo.insert()

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec delete_payment_method(PaymentMethod.t()) ::
          {:ok, PaymentMethod.t()} | {:error, term()}
  def delete_payment_method(%PaymentMethod{} = payment_method) do
    emit_telemetry(:delete_payment_method, %{payment_method_id: payment_method.id}, fn ->
      case Stripe.PaymentMethod.detach(payment_method.external_id, %{}, request_opts()) do
        {:ok, _stripe_pm} ->
          payment_method
          |> PaymentMethod.changeset(%{status: "canceled"})
          |> Repo.update()

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec set_default_payment_method(Workspace.t(), PaymentMethod.t()) ::
          {:ok, PaymentMethod.t()} | {:error, term()}
  def set_default_payment_method(%Workspace{} = workspace, %PaymentMethod{} = payment_method) do
    emit_telemetry(:set_default_payment_method, %{workspace_id: workspace.id}, fn ->
      customer_id = require_stripe_customer_id!(workspace)

      case Stripe.Customer.update(
             customer_id,
             %{
               invoice_settings: %{
                 default_payment_method: payment_method.external_id
               }
             },
             request_opts()
           ) do
        {:ok, _customer} ->
          Repo.update_all(
            from(pm in PaymentMethod, where: pm.workspace_id == ^workspace.id),
            set: [is_default: false]
          )

          payment_method
          |> PaymentMethod.changeset(%{is_default: true})
          |> Repo.update()

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec list_payment_methods(Workspace.t()) ::
          {:ok, list(PaymentMethod.t())} | {:error, term()}
  def list_payment_methods(%Workspace{} = workspace) do
    emit_telemetry(:list_payment_methods, %{workspace_id: workspace.id}, fn ->
      customer_id = get_stripe_customer_id(workspace)

      if customer_id do
        case Stripe.Customer.list_payment_methods(
               customer_id,
               %{type: "card"},
               request_opts()
             ) do
          {:ok, stripe_list} ->
            sync_payment_methods(workspace, stripe_list.data)

            payment_methods =
              Repo.all(
                from pm in PaymentMethod,
                  where: pm.workspace_id == ^workspace.id,
                  where: pm.status == "active",
                  order_by: [desc: pm.is_default, desc: pm.inserted_at],
                  limit: 1_000
              )

            {:ok, payment_methods}

          {:error, err} ->
            map_stripe_error(err)
        end
      else
        payment_methods =
          Repo.all(
            from pm in PaymentMethod,
              where: pm.workspace_id == ^workspace.id,
              where: pm.status == "active",
              order_by: [desc: pm.is_default, desc: pm.inserted_at],
              limit: 1_000
          )

        {:ok, payment_methods}
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Invoice Management
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_invoice(Workspace.t(), list(map())) :: {:ok, map()} | {:error, term()}
  def create_invoice(%Workspace{} = workspace, line_items) do
    emit_telemetry(:create_invoice, %{workspace_id: workspace.id}, fn ->
      customer_id = require_stripe_customer_id!(workspace)

      case Stripe.Invoice.create(%{customer: customer_id}, request_opts()) do
        {:ok, stripe_invoice} ->
          line_item_results =
            Enum.map(line_items, fn item ->
              Stripe.Invoiceitem.create(
                Map.merge(
                  %{customer: customer_id, invoice: stripe_invoice.id},
                  normalize_line_item(item)
                ),
                request_opts()
              )
            end)

          errors = Enum.filter(line_item_results, &match?({:error, _}, &1))

          if Enum.empty?(errors) do
            invoice_attrs = %{
              workspace_id: workspace.id,
              external_id: stripe_invoice.id,
              invoice_number: stripe_invoice.number,
              status: to_string(stripe_invoice.status || "draft"),
              amount_due: cents_to_decimal(stripe_invoice.amount_due),
              amount_paid: cents_to_decimal(stripe_invoice.amount_paid || 0),
              amount_remaining: cents_to_decimal(stripe_invoice.amount_remaining || 0),
              currency: (stripe_invoice.currency || "usd") |> String.upcase(),
              line_items: line_items,
              metadata: %{
                "provider" => "stripe",
                "stripe_invoice_id" => stripe_invoice.id
              }
            }

            case %Invoice{} |> Invoice.changeset(invoice_attrs) |> Repo.insert() do
              {:ok, invoice} ->
                {:ok, Map.from_struct(invoice) |> Map.delete(:__meta__)}

              {:error, changeset} ->
                {:error, {:persistence_error, changeset}}
            end
          else
            {:error, first_err} = List.first(errors)
            map_stripe_error(first_err)
          end

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec retrieve_invoice(String.t()) :: {:ok, map()} | {:error, term()}
  def retrieve_invoice(invoice_id) do
    emit_telemetry(:retrieve_invoice, %{invoice_id: invoice_id}, fn ->
      case Stripe.Invoice.retrieve(invoice_id, %{}, request_opts()) do
        {:ok, stripe_invoice} ->
          {:ok, stripe_invoice_to_map(stripe_invoice)}

        {:error, _err} ->
          case Repo.get(Invoice, invoice_id) do
            nil -> {:error, :not_found}
            invoice -> {:ok, Map.from_struct(invoice) |> Map.delete(:__meta__)}
          end
      end
    end)
  end

  @impl true
  @spec list_invoices(Workspace.t(), DateTime.t(), DateTime.t()) ::
          {:ok, list(map())} | {:error, term()}
  def list_invoices(%Workspace{} = workspace, start_date, end_date) do
    emit_telemetry(:list_invoices, %{workspace_id: workspace.id}, fn ->
      customer_id = get_stripe_customer_id(workspace)

      if customer_id do
        params = %{
          customer: customer_id,
          created: %{gte: DateTime.to_unix(start_date), lte: DateTime.to_unix(end_date)},
          limit: 100
        }

        case Stripe.Invoice.list(params, request_opts()) do
          {:ok, stripe_list} ->
            invoices = Enum.map(stripe_list.data, &stripe_invoice_to_map/1)
            {:ok, invoices}

          {:error, err} ->
            map_stripe_error(err)
        end
      else
        invoices =
          Repo.all(
            from i in Invoice,
              where: i.workspace_id == ^workspace.id,
              where: i.inserted_at >= ^start_date,
              where: i.inserted_at <= ^end_date,
              order_by: [desc: i.inserted_at],
              limit: 1_000
          )

        {:ok, invoices}
      end
    end)
  end

  @impl true
  @spec void_invoice(String.t()) :: {:ok, map()} | {:error, term()}
  def void_invoice(invoice_id) do
    emit_telemetry(:void_invoice, %{invoice_id: invoice_id}, fn ->
      case Stripe.Invoice.void_invoice(invoice_id, %{}, request_opts()) do
        {:ok, stripe_invoice} ->
          maybe_update_local_invoice(invoice_id, %{status: "void", voided_at: DateTime.utc_now()})
          {:ok, stripe_invoice_to_map(stripe_invoice)}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Payment Processing
  # ---------------------------------------------------------------------------

  @impl true
  @spec charge_payment_method(PaymentMethod.t(), Decimal.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def charge_payment_method(%PaymentMethod{} = payment_method, amount, currency, description) do
    emit_telemetry(:charge_payment_method, %{payment_method_id: payment_method.id}, fn ->
      amount_cents = decimal_to_cents(amount)

      params = %{
        amount: amount_cents,
        currency: String.downcase(currency),
        payment_method: payment_method.external_id,
        description: description,
        confirm: true,
        automatic_payment_methods: %{enabled: true, allow_redirects: "never"}
      }

      case Stripe.PaymentIntent.create(params, request_opts()) do
        {:ok, intent} ->
          {:ok,
           %{
             id: intent.id,
             payment_method_id: payment_method.id,
             amount: amount,
             amount_cents: amount_cents,
             currency: currency,
             description: description,
             status: to_string(intent.status),
             created_at: unix_to_datetime(intent.created)
           }}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec refund_charge(String.t(), Decimal.t() | nil, String.t() | nil) ::
          {:ok, map()} | {:error, term()}
  def refund_charge(charge_id, amount, reason) do
    emit_telemetry(:refund_charge, %{charge_id: charge_id}, fn ->
      params =
        %{payment_intent: charge_id}
        |> maybe_put_param(:amount, amount && decimal_to_cents(amount))
        |> maybe_put_param(:reason, map_refund_reason(reason))

      case Stripe.Refund.create(params, request_opts()) do
        {:ok, refund} ->
          {:ok,
           %{
             id: refund.id,
             charge_id: charge_id,
             amount: amount || cents_to_decimal(refund.amount),
             reason: reason,
             status: to_string(refund.status),
             created_at: unix_to_datetime(refund.created)
           }}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec list_payments(Workspace.t(), DateTime.t(), DateTime.t()) ::
          {:ok, list(map())} | {:error, term()}
  def list_payments(%Workspace{} = workspace, start_date, end_date) do
    emit_telemetry(:list_payments, %{workspace_id: workspace.id}, fn ->
      customer_id = get_stripe_customer_id(workspace)

      if customer_id do
        params = %{
          customer: customer_id,
          created: %{gte: DateTime.to_unix(start_date), lte: DateTime.to_unix(end_date)},
          limit: 100
        }

        case Stripe.PaymentIntent.list(params, request_opts()) do
          {:ok, stripe_list} ->
            payments =
              Enum.map(stripe_list.data, fn intent ->
                %{
                  id: intent.id,
                  amount: cents_to_decimal(intent.amount),
                  currency: intent.currency,
                  status: to_string(intent.status),
                  description: intent.description,
                  created_at: unix_to_datetime(intent.created)
                }
              end)

            {:ok, payments}

          {:error, err} ->
            map_stripe_error(err)
        end
      else
        {:ok, []}
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Webhook Processing
  # ---------------------------------------------------------------------------

  @impl true
  @spec process_webhook(map(), String.t() | nil) :: {:ok, map()} | {:error, term()}
  def process_webhook(payload, signature) do
    emit_telemetry(:process_webhook, %{}, fn ->
      raw_payload = if is_binary(payload), do: payload, else: Jason.encode!(payload)

      case Stripe.Webhook.construct_event(raw_payload, signature, webhook_secret()) do
        {:ok, event} ->
          handle_webhook_event(event)

        {:error, reason} ->
          Logger.warning("Stripe webhook verification failed: #{inspect(reason)}")
          {:error, {:webhook_verification_failed, reason}}
      end
    end)
  end

  @impl true
  @spec verify_webhook_signature(binary(), String.t()) :: :ok | {:error, :invalid_signature}
  def verify_webhook_signature(payload, signature) do
    case Stripe.Webhook.construct_event(payload, signature, webhook_secret()) do
      {:ok, _event} -> :ok
      {:error, _reason} -> {:error, :invalid_signature}
    end
  end

  # ---------------------------------------------------------------------------
  # Customer Management
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_customer(Workspace.t()) :: {:ok, map()} | {:error, term()}
  def create_customer(%Workspace{} = workspace) do
    emit_telemetry(:create_customer, %{workspace_id: workspace.id}, fn ->
      metadata = workspace.metadata || %{}

      params = %{
        email: metadata["contact_email"],
        name: workspace.name,
        metadata: %{"workspace_id" => workspace.id, "workspace_slug" => workspace.slug}
      }

      case Stripe.Customer.create(params, request_opts()) do
        {:ok, customer} ->
          updated_metadata = Map.put(metadata, "stripe_customer_id", customer.id)

          workspace
          |> Workspace.changeset(%{metadata: updated_metadata})
          |> Repo.update()

          {:ok,
           %{
             id: customer.id,
             workspace_id: workspace.id,
             email: customer.email,
             name: customer.name,
             created_at: unix_to_datetime(customer.created)
           }}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec update_customer(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def update_customer(customer_id, updates) do
    emit_telemetry(:update_customer, %{customer_id: customer_id}, fn ->
      stripe_updates =
        updates
        |> Map.take(["email", "name", "description", "phone", "metadata"])
        |> Enum.map(fn {k, v} -> {String.to_existing_atom(k), v} end)
        |> Map.new()

      case Stripe.Customer.update(customer_id, stripe_updates, request_opts()) do
        {:ok, customer} ->
          {:ok,
           %{
             id: customer.id,
             email: customer.email,
             name: customer.name,
             description: customer.description
           }}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec delete_customer(String.t()) :: {:ok, map()} | {:error, term()}
  def delete_customer(customer_id) do
    emit_telemetry(:delete_customer, %{customer_id: customer_id}, fn ->
      case Stripe.Customer.delete(customer_id, request_opts()) do
        {:ok, deleted} ->
          {:ok, %{id: deleted.id, deleted: true}}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Usage Reporting
  # ---------------------------------------------------------------------------

  @impl true
  @spec report_usage(Subscription.t(), map()) :: {:ok, map()} | {:error, term()}
  def report_usage(%Subscription{} = subscription, usage_data) do
    emit_telemetry(:report_usage, %{subscription_id: subscription.id}, fn ->
      case Stripe.Subscription.retrieve(subscription.external_id, %{}, request_opts()) do
        {:ok, stripe_sub} ->
          item_id = get_first_item_id(stripe_sub)

          params = %{
            quantity: usage_data["quantity"] || Map.get(usage_data, :quantity) || 1,
            timestamp: DateTime.to_unix(DateTime.utc_now()),
            action: :increment
          }

          case Stripe.UsageRecord.create(item_id, params, request_opts()) do
            {:ok, record} ->
              {:ok,
               %{
                 id: record.id,
                 subscription_id: subscription.id,
                 subscription_item_id: item_id,
                 quantity: record.quantity,
                 timestamp: record.timestamp,
                 usage_data: usage_data,
                 reported_at: DateTime.utc_now()
               }}

            {:error, err} ->
              map_stripe_error(err)
          end

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec get_usage_records(Subscription.t(), DateTime.t(), DateTime.t()) ::
          {:ok, list(map())} | {:error, term()}
  def get_usage_records(%Subscription{} = subscription, _start_date, _end_date) do
    emit_telemetry(:get_usage_records, %{subscription_id: subscription.id}, fn ->
      case Stripe.Subscription.retrieve(subscription.external_id, %{}, request_opts()) do
        {:ok, stripe_sub} ->
          item_id = get_first_item_id(stripe_sub)

          case Stripe.UsageRecordSummary.list(item_id, %{limit: 100}, request_opts()) do
            {:ok, stripe_list} ->
              records =
                Enum.map(stripe_list.data, fn summary ->
                  %{
                    id: summary.id,
                    subscription_item: summary.subscription_item,
                    total_usage: summary.total_usage,
                    period: summary.period,
                    invoice: summary.invoice
                  }
                end)

              {:ok, records}

            {:error, err} ->
              map_stripe_error(err)
          end

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Plan Management
  # ---------------------------------------------------------------------------

  @impl true
  @spec list_plans() :: {:ok, list(map())} | {:error, term()}
  def list_plans do
    emit_telemetry(:list_plans, %{}, fn ->
      case Stripe.Price.list(%{active: true, limit: 100}, request_opts()) do
        {:ok, stripe_list} ->
          plans =
            Enum.map(stripe_list.data, fn price ->
              %{
                id: price.id,
                name: get_price_name(price),
                amount: cents_to_decimal(price.unit_amount || 0),
                currency: (price.currency || "usd") |> String.upcase(),
                interval: get_in_map(price.recurring, :interval) || "month",
                interval_count: get_in_map(price.recurring, :interval_count) || 1,
                active: price.active,
                metadata: price.metadata
              }
            end)

          {:ok, plans}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec get_plan(String.t()) :: {:ok, map()} | {:error, term()}
  def get_plan(plan_id) do
    emit_telemetry(:get_plan, %{plan_id: plan_id}, fn ->
      case Stripe.Price.retrieve(plan_id, %{}, request_opts()) do
        {:ok, price} ->
          {:ok,
           %{
             id: price.id,
             name: get_price_name(price),
             amount: cents_to_decimal(price.unit_amount || 0),
             currency: (price.currency || "usd") |> String.upcase(),
             interval: get_in_map(price.recurring, :interval) || "month",
             interval_count: get_in_map(price.recurring, :interval_count) || 1,
             active: price.active,
             metadata: price.metadata
           }}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Checkout Sessions
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_checkout_session(Workspace.t(), String.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def create_checkout_session(%Workspace{} = workspace, plan_id, success_url, cancel_url) do
    emit_telemetry(:create_checkout_session, %{workspace_id: workspace.id}, fn ->
      customer_id = get_stripe_customer_id(workspace)

      params =
        %{
          mode: "subscription",
          line_items: [%{price: plan_id, quantity: 1}],
          success_url: success_url,
          cancel_url: cancel_url,
          metadata: %{"workspace_id" => workspace.id}
        }
        |> maybe_put_param(:customer, customer_id)

      case Stripe.Checkout.Session.create(params, request_opts()) do
        {:ok, session} ->
          {:ok,
           %{
             id: session.id,
             workspace_id: workspace.id,
             plan_id: plan_id,
             success_url: success_url,
             cancel_url: cancel_url,
             url: session.url,
             created_at: unix_to_datetime(session.created)
           }}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  @impl true
  @spec retrieve_checkout_session(String.t()) :: {:ok, map()} | {:error, term()}
  def retrieve_checkout_session(session_id) do
    emit_telemetry(:retrieve_checkout_session, %{session_id: session_id}, fn ->
      case Stripe.Checkout.Session.retrieve(session_id, %{}, request_opts()) do
        {:ok, session} ->
          {:ok,
           %{
             id: session.id,
             status: to_string(session.status),
             payment_status: to_string(session.payment_status),
             customer: session.customer,
             subscription: session.subscription,
             url: session.url
           }}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Portal Sessions
  # ---------------------------------------------------------------------------

  @impl true
  @spec create_portal_session(Workspace.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def create_portal_session(%Workspace{} = workspace, return_url) do
    emit_telemetry(:create_portal_session, %{workspace_id: workspace.id}, fn ->
      customer_id = require_stripe_customer_id!(workspace)

      params = %{customer: customer_id, return_url: return_url}

      case Stripe.BillingPortal.Session.create(params, request_opts()) do
        {:ok, session} ->
          {:ok,
           %{
             id: session.id,
             workspace_id: workspace.id,
             return_url: return_url,
             url: session.url,
             created_at: unix_to_datetime(session.created)
           }}

        {:error, err} ->
          map_stripe_error(err)
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  @spec unix_to_datetime(integer() | nil) :: DateTime.t() | nil
  defp unix_to_datetime(nil), do: nil
  defp unix_to_datetime(unix) when is_integer(unix), do: DateTime.from_unix!(unix)

  @spec cents_to_decimal(integer() | nil) :: Decimal.t()
  defp cents_to_decimal(nil), do: Decimal.new("0")

  defp cents_to_decimal(cents) when is_integer(cents) do
    Decimal.div(Decimal.new(cents), Decimal.new(100))
  end

  @spec decimal_to_cents(Decimal.t()) :: integer()
  defp decimal_to_cents(%Decimal{} = amount) do
    amount |> Decimal.mult(Decimal.new(100)) |> Decimal.round(0) |> Decimal.to_integer()
  end

  @spec extract_card_data(map()) :: map()
  defp extract_card_data(%{card: nil}), do: %{}

  defp extract_card_data(%{card: card}) when is_map(card) do
    %{
      brand: get_in_map(card, :brand) || get_in_map(card, "brand"),
      last4: get_in_map(card, :last4) || get_in_map(card, "last4"),
      exp_month: get_in_map(card, :exp_month) || get_in_map(card, "exp_month"),
      exp_year: get_in_map(card, :exp_year) || get_in_map(card, "exp_year"),
      fingerprint: get_in_map(card, :fingerprint) || get_in_map(card, "fingerprint")
    }
  end

  defp extract_card_data(_), do: %{}

  @spec get_first_item_id(map()) :: String.t()
  defp get_first_item_id(%{items: %{data: [item | _]}}), do: item.id
  defp get_first_item_id(_), do: raise("Subscription has no items")

  @spec extract_interval(map()) :: String.t()
  defp extract_interval(%{items: %{data: [item | _]}}) do
    price = item.price || item.plan
    get_in_map(price, :recurring) |> get_in_map(:interval) || "month"
  rescue
    _ -> "month"
  end

  defp extract_interval(_), do: "month"

  @spec extract_interval_count(map()) :: integer()
  defp extract_interval_count(%{items: %{data: [item | _]}}) do
    price = item.price || item.plan
    get_in_map(price, :recurring) |> get_in_map(:interval_count) || 1
  rescue
    _ -> 1
  end

  defp extract_interval_count(_), do: 1

  @spec resolve_plan_amount(String.t()) :: Decimal.t()
  defp resolve_plan_amount(plan_id) do
    alias Sparkline.Billing.ProviderProductMapping

    environment = get_environment()

    internal_package_id =
      case plan_id do
        id when id in ["basic", "price_basic"] -> "starter"
        id when id in ["standard", "price_standard"] -> "pro"
        _ -> nil
      end

    if internal_package_id do
      case ProviderProductMapping.get_by_package_id(internal_package_id, "stripe", environment) do
        {:ok, mapping} ->
          Decimal.div(Decimal.new(mapping.price_cents), Decimal.new(100))

        {:error, _} ->
          case Stripe.Price.retrieve(plan_id, %{}, request_opts()) do
            {:ok, price} -> cents_to_decimal(price.unit_amount || 0)
            {:error, _} -> Decimal.new("0")
          end
      end
    else
      case Stripe.Price.retrieve(plan_id, %{}, request_opts()) do
        {:ok, price} -> cents_to_decimal(price.unit_amount || 0)
        {:error, _} -> Decimal.new("0")
      end
    end
  end

  @spec get_price_name(map()) :: String.t()
  defp get_price_name(price) do
    cond do
      is_binary(price.nickname) and price.nickname != "" -> price.nickname
      is_map(price.product) and is_binary(Map.get(price.product, :name)) -> price.product.name
      true -> "Plan #{price.id}"
    end
  end

  @spec normalize_line_item(map()) :: map()
  defp normalize_line_item(item) do
    %{}
    |> maybe_put_param(:amount, item["amount"] || Map.get(item, :amount))
    |> maybe_put_param(:currency, item["currency"] || Map.get(item, :currency))
    |> maybe_put_param(:description, item["description"] || Map.get(item, :description))
    |> maybe_put_param(:quantity, item["quantity"] || Map.get(item, :quantity))
  end

  @spec maybe_put_param(map(), atom(), term()) :: map()
  defp maybe_put_param(params, _key, nil), do: params
  defp maybe_put_param(params, key, value), do: Map.put(params, key, value)

  @spec map_refund_reason(String.t() | nil) :: atom() | nil
  defp map_refund_reason(nil), do: nil
  defp map_refund_reason("duplicate"), do: :duplicate
  defp map_refund_reason("fraudulent"), do: :fraudulent
  defp map_refund_reason("requested_by_customer"), do: :requested_by_customer
  defp map_refund_reason(_), do: :requested_by_customer

  @spec stripe_invoice_to_map(map()) :: map()
  defp stripe_invoice_to_map(stripe_invoice) do
    %{
      id: stripe_invoice.id,
      number: stripe_invoice.number,
      status: to_string(stripe_invoice.status),
      amount_due: cents_to_decimal(stripe_invoice.amount_due),
      amount_paid: cents_to_decimal(stripe_invoice.amount_paid || 0),
      amount_remaining: cents_to_decimal(stripe_invoice.amount_remaining || 0),
      currency: (stripe_invoice.currency || "usd") |> String.upcase(),
      hosted_invoice_url: stripe_invoice.hosted_invoice_url,
      pdf: stripe_invoice.invoice_pdf,
      period_start: unix_to_datetime(stripe_invoice.period_start),
      period_end: unix_to_datetime(stripe_invoice.period_end),
      created_at: unix_to_datetime(stripe_invoice.created)
    }
  end

  @spec maybe_update_local_invoice(String.t(), map()) :: :ok
  defp maybe_update_local_invoice(external_id, attrs) do
    case Repo.one(from(i in Invoice, where: i.external_id == ^external_id)) do
      nil -> :ok
      invoice -> invoice |> Invoice.changeset(attrs) |> Repo.update() && :ok
    end
  end

  @spec sync_payment_methods(Workspace.t(), list()) :: :ok
  defp sync_payment_methods(_workspace, []), do: :ok

  defp sync_payment_methods(workspace, stripe_methods) do
    # PERF: Pre-fetch all existing payment methods by external_id (eliminates N+1)
    stripe_external_ids = Enum.map(stripe_methods, & &1.id)

    existing_ids =
      from(pm in PaymentMethod,
        where: pm.external_id in ^stripe_external_ids,
        select: pm.external_id,
        limit: 10_000
      )
      |> Repo.all()
      |> MapSet.new()

    Enum.each(stripe_methods, fn stripe_pm ->
      if stripe_pm.id not in existing_ids do
        card_data = extract_card_data(stripe_pm)
        billing_details = stripe_pm.billing_details || %{}

        attrs = %{
          workspace_id: workspace.id,
          external_id: stripe_pm.id,
          type: to_string(stripe_pm.type),
          status: "active",
          card_brand: Map.get(card_data, :brand),
          card_last4: Map.get(card_data, :last4),
          card_exp_month: Map.get(card_data, :exp_month),
          card_exp_year: Map.get(card_data, :exp_year),
          card_fingerprint: Map.get(card_data, :fingerprint),
          billing_name: get_in_map(billing_details, :name) || get_in_map(billing_details, "name"),
          billing_email:
            get_in_map(billing_details, :email) || get_in_map(billing_details, "email"),
          metadata: %{"provider" => "stripe", "synced" => "true"}
        }

        %PaymentMethod{} |> PaymentMethod.changeset(attrs) |> Repo.insert()
      end
    end)

    :ok
  end

  @spec get_in_map(map() | struct() | nil, atom() | String.t()) :: term()
  defp get_in_map(nil, _key), do: nil
  defp get_in_map(map, key) when is_map(map), do: Map.get(map, key)

  # ---------------------------------------------------------------------------
  # Webhook event handlers
  # ---------------------------------------------------------------------------

  @spec handle_webhook_event(map()) :: {:ok, map()} | {:error, term()}
  defp handle_webhook_event(%{type: "invoice.paid"} = event) do
    invoice_data = event.data.object
    update_local_invoice_from_stripe(invoice_data, "paid")
    {:ok, %{processed: true, event_type: event.type, invoice_id: invoice_data.id}}
  end

  defp handle_webhook_event(%{type: "invoice.payment_failed"} = event) do
    invoice_data = event.data.object
    update_local_invoice_from_stripe(invoice_data, "open")

    if invoice_data.subscription do
      update_subscription_status(invoice_data.subscription, "past_due")
    end

    {:ok, %{processed: true, event_type: event.type, invoice_id: invoice_data.id}}
  end

  defp handle_webhook_event(%{type: "customer.subscription.updated"} = event) do
    sub_data = event.data.object
    update_subscription_from_stripe(sub_data)
    {:ok, %{processed: true, event_type: event.type, subscription_id: sub_data.id}}
  end

  defp handle_webhook_event(%{type: "customer.subscription.deleted"} = event) do
    sub_data = event.data.object
    update_subscription_status(sub_data.id, "canceled")
    {:ok, %{processed: true, event_type: event.type, subscription_id: sub_data.id}}
  end

  defp handle_webhook_event(%{type: "checkout.session.completed"} = event) do
    session_data = event.data.object
    Logger.info("Checkout session completed: #{session_data.id}")
    {:ok, %{processed: true, event_type: event.type, session_id: session_data.id}}
  end

  defp handle_webhook_event(%{type: event_type} = _event) do
    Logger.info("Unhandled Stripe webhook event type: #{event_type}")
    {:ok, %{processed: true, event_type: event_type, handled: false}}
  end

  @spec update_local_invoice_from_stripe(map(), String.t()) :: :ok
  defp update_local_invoice_from_stripe(invoice_data, status) do
    external_id = Map.get(invoice_data, :id)
    if external_id, do: maybe_update_local_invoice(external_id, %{status: status})
    :ok
  end

  @spec update_subscription_status(String.t(), String.t()) :: :ok
  defp update_subscription_status(external_id, status) do
    case Repo.one(from(s in Subscription, where: s.external_id == ^external_id)) do
      nil -> :ok
      sub -> sub |> Subscription.changeset(%{status: status}) |> Repo.update() && :ok
    end
  end

  @spec update_subscription_from_stripe(map()) :: :ok
  defp update_subscription_from_stripe(sub_data) do
    external_id = Map.get(sub_data, :id)

    if external_id do
      case Repo.one(from(s in Subscription, where: s.external_id == ^external_id)) do
        nil ->
          :ok

        sub ->
          attrs = %{
            status: to_string(Map.get(sub_data, :status, sub.status)),
            cancel_at_period_end:
              Map.get(sub_data, :cancel_at_period_end, sub.cancel_at_period_end)
          }

          sub |> Subscription.changeset(attrs) |> Repo.update()
          :ok
      end
    else
      :ok
    end
  end
end
