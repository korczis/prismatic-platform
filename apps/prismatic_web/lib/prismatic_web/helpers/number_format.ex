defmodule PrismaticWeb.Helpers.NumberFormat do
  @moduledoc """
  Thousands-delimited number and currency formatting for templates.

  Replaces the unmaintained `number` package, whose `decimal` requirement
  (`~> 1.5 or ~> 2.0`) blocked the upgrade to decimal 3.x (GHSA-rhv4-8758-jx7v).
  The two functions keep the names, defaults, and output of
  `Number.Delimit.number_to_delimited/2` and `Number.Currency.number_to_currency/2`
  for the options this application uses.

  Note the inherited default of **two decimal places**: an integer renders as
  `"1,234.00"` unless the caller passes `precision: 0`.

  ## Options

    * `:precision` - number of decimal places, rounded half-up. Default: `2`
    * `:delimiter` - thousands delimiter. Default: `","`
    * `:separator` - decimal separator. Default: `"."`
    * `:unit` - currency symbol (`number_to_currency/2` only). Default: `"$"`

  The `:format` / `:negative_format` currency options and the `config :number`
  application overrides of the original package were never used here and are
  not reimplemented.
  """

  @type formattable :: integer() | float() | Decimal.t() | String.t()

  @default_precision 2
  @default_delimiter ","
  @default_separator "."
  @default_unit "$"

  @doc """
  Formats a number with grouped thousands.

  ## Examples

      iex> PrismaticWeb.Helpers.NumberFormat.number_to_delimited(12345678)
      "12,345,678.00"

      iex> PrismaticWeb.Helpers.NumberFormat.number_to_delimited(12345678, precision: 0)
      "12,345,678"

      iex> PrismaticWeb.Helpers.NumberFormat.number_to_delimited(-234234.234)
      "-234,234.23"

      iex> PrismaticWeb.Helpers.NumberFormat.number_to_delimited(nil)
      nil
  """
  @spec number_to_delimited(nil, keyword()) :: nil
  @spec number_to_delimited(formattable(), keyword()) :: String.t()
  def number_to_delimited(number, options \\ [])
  def number_to_delimited(nil, _options), do: nil

  def number_to_delimited(number, options) when is_list(options) do
    decimal = to_decimal(number)
    prefix = if Decimal.negative?(decimal), do: "-", else: ""

    prefix <> delimit(Decimal.abs(decimal), options)
  end

  @doc """
  Formats a number as a currency amount.

  ## Examples

      iex> PrismaticWeb.Helpers.NumberFormat.number_to_currency(1000)
      "$1,000.00"

      iex> PrismaticWeb.Helpers.NumberFormat.number_to_currency(-234234.23)
      "-$234,234.23"

      iex> PrismaticWeb.Helpers.NumberFormat.number_to_currency(1000, unit: "£")
      "£1,000.00"

      iex> PrismaticWeb.Helpers.NumberFormat.number_to_currency(nil)
      nil
  """
  @spec number_to_currency(nil, keyword()) :: nil
  @spec number_to_currency(formattable(), keyword()) :: String.t()
  def number_to_currency(number, options \\ [])
  def number_to_currency(nil, _options), do: nil

  def number_to_currency(number, options) when is_list(options) do
    decimal = to_decimal(number)
    prefix = if Decimal.negative?(decimal), do: "-", else: ""
    unit = Keyword.get(options, :unit, @default_unit)

    prefix <> unit <> delimit(Decimal.abs(decimal), options)
  end

  # `decimal` is non-negative here; the sign is rendered by the caller so that a
  # negative value rounding to zero still shows its sign ("-0.00"), as `number` did.
  defp delimit(decimal, options) do
    precision = Keyword.get(options, :precision, @default_precision)
    delimiter = Keyword.get(options, :delimiter, @default_delimiter)
    separator = Keyword.get(options, :separator, @default_separator)

    rounded = decimal |> Decimal.round(precision) |> Decimal.to_string(:normal)

    {integer_part, fraction} =
      case String.split(rounded, ".", parts: 2) do
        [integer_part, fraction] -> {integer_part, fraction}
        [integer_part] -> {integer_part, ""}
      end

    grouped = group_thousands(integer_part, delimiter)

    # The fraction is padded rather than trusted: decimal 3.x caps a rounded result
    # at 34 significant digits, so a 33-digit integer comes back with one decimal
    # place instead of the two that were asked for.
    if precision > 0 do
      grouped <> separator <> String.pad_trailing(fraction, precision, "0")
    else
      grouped
    end
  end

  defp group_thousands(digits, delimiter) do
    digits
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map_join(delimiter, &Enum.join/1)
    |> String.reverse()
  end

  defp to_decimal(number) when is_integer(number), do: Decimal.new(number)
  defp to_decimal(number) when is_float(number), do: Decimal.from_float(number)
  defp to_decimal(number) when is_binary(number), do: Decimal.new(number)
  defp to_decimal(%Decimal{coef: coef} = number) when is_integer(coef), do: number
end
