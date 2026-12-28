defmodule PersonalSite.Cursors do
  @moduledoc """
  Cursors context.
  """

  @topic "cursors"
  @min 0
  @max 100

  def topic, do: @topic

  def get_hsl(s) do
    hue = s |> to_charlist() |> Enum.sum() |> rem(360)

    "hsl(#{hue}, 70%, 40%)"
  end

  @doc """
  Normalises a client-supplied cursor coordinate to a bounded percentage.

  Accepts integers and floats only; everything else is rejected.
  """
  @spec position(term()) :: {:ok, number()} | :error
  def position(value) when is_number(value) and value >= @min and value <= @max,
    do: {:ok, value / 1}

  def position(_), do: :error

  @spec valid_position?(term()) :: boolean()
  def valid_position?(value), do: match?({:ok, _}, position(value))
end
