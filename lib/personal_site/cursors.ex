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
  Validates a client-supplied cursor coordinate.

  Coordinates are percentages and must be numbers between 0 and 100.
  """
  @spec position(term()) :: {:ok, number()} | :error
  def position(value) when is_number(value) and value >= @min and value <= @max,
    do: {:ok, value}

  def position(_), do: :error

  @doc """
  Builds the public view of a cursor from untrusted presence metadata.

  Unknown or malformed fields are replaced with safe defaults rather than
  propagated to the template.
  """
  @spec view(map()) :: map()
  def view(meta) when is_map(meta) do
    name = if is_binary(meta[:name]), do: meta[:name], else: ""

    %{
      socket_id: meta[:socket_id],
      name: name,
      hsl: get_hsl(name),
      x: valid_position(meta[:x]),
      y: valid_position(meta[:y])
    }
  end

  defp valid_position(value) do
    case position(value) do
      {:ok, value} -> value
      :error -> nil
    end
  end
end
