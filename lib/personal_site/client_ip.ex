defmodule PersonalSite.ClientIP do
  @moduledoc """
  Resolves the client IP for a request behind an optional reverse proxy.

  Proxies append the peer they saw to `x-forwarded-for`, so the rightmost
  entry is the client. Only the rightmost entry is trusted: earlier entries
  are client-supplied and must not be used.
  """

  @forwarded_header "x-forwarded-for"

  @doc """
  Resolves the client IP for a `Plug.Conn`.

  Falls back to the peer address when the header is absent, unparseable, or
  when proxy headers are not enabled.
  """
  @spec from_conn(Plug.Conn.t()) :: :inet.ip_address()
  def from_conn(conn) do
    headers = Plug.Conn.get_req_header(conn, @forwarded_header)
    from_peer_and_headers(conn.remote_ip, headers)
  end

  @doc """
  Resolves the client IP from the peer address and `x-forwarded-for` values.
  """
  @spec from_peer_and_headers(:inet.ip_address(), [String.t()] | String.t() | nil) ::
          :inet.ip_address()
  def from_peer_and_headers(peer, headers) when is_tuple(peer) do
    if trust_proxy_headers?() do
      headers |> List.wrap() |> rightmost_ip() || peer
    else
      peer
    end
  end

  @doc """
  Resolves the client IP for a LiveView `socket` from its connect info.
  """
  @spec from_socket(Phoenix.LiveView.Socket.t()) :: :inet.ip_address() | nil
  def from_socket(socket) do
    case Phoenix.LiveView.get_connect_info(socket, :peer_data) do
      %{address: address} -> from_peer_and_headers(address, socket_x_headers(socket))
      _ -> nil
    end
  rescue
    _ -> nil
  end

  @doc """
  Formats an IP address for use in rate-limit keys and logs.
  """
  @spec to_string(:inet.ip_address() | String.t() | term()) :: String.t()
  def to_string(ip) when is_tuple(ip), do: ip |> :inet.ntoa() |> Kernel.to_string()
  def to_string(ip) when is_binary(ip), do: ip
  def to_string(_), do: "unknown"

  defp socket_x_headers(socket) do
    case Phoenix.LiveView.get_connect_info(socket, :x_headers) do
      headers when is_list(headers) -> List.wrap(headers)
      _ -> []
    end
  end

  defp trust_proxy_headers? do
    Application.get_env(:personal_site, :trust_proxy_headers, false)
  end

  defp rightmost_ip(headers) do
    headers
    |> Enum.flat_map(&String.split(&1, ","))
    |> Enum.map(&String.trim/1)
    |> Enum.reverse()
    |> Enum.find_value(&parse_ip/1)
  end

  defp parse_ip(value) when value != "" do
    case :inet.parse_address(String.to_charlist(value)) do
      {:ok, ip} -> ip
      {:error, _} -> nil
    end
  end

  defp parse_ip(_), do: nil
end
