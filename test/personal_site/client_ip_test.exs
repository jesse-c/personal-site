defmodule PersonalSite.ClientIPTest do
  use ExUnit.Case, async: false

  alias PersonalSite.ClientIP

  setup do
    previous = Application.get_env(:personal_site, :trust_proxy_headers)

    on_exit(fn ->
      if is_nil(previous),
        do: Application.delete_env(:personal_site, :trust_proxy_headers),
        else: Application.put_env(:personal_site, :trust_proxy_headers, previous)
    end)

    :ok
  end

  describe "from_peer_and_headers/2" do
    test "returns the peer when proxy headers are not trusted" do
      Application.put_env(:personal_site, :trust_proxy_headers, false)

      assert {10, 0, 0, 1} =
               ClientIP.from_peer_and_headers({10, 0, 0, 1}, ["203.0.113.7"])
    end

    test "returns the peer when the header is missing or invalid" do
      Application.put_env(:personal_site, :trust_proxy_headers, true)

      assert {10, 0, 0, 1} = ClientIP.from_peer_and_headers({10, 0, 0, 1}, [])
      assert {10, 0, 0, 1} = ClientIP.from_peer_and_headers({10, 0, 0, 1}, ["not-an-ip"])
    end

    test "takes the rightmost IP from x-forwarded-for" do
      Application.put_env(:personal_site, :trust_proxy_headers, true)

      assert {203, 0, 113, 7} =
               ClientIP.from_peer_and_headers(
                 {10, 0, 0, 1},
                 ["198.51.100.23, 203.0.113.7"]
               )
    end

    test "handles multiple header values and IPv6" do
      Application.put_env(:personal_site, :trust_proxy_headers, true)

      assert {0x2001, 0xDB8, 0, 0, 0, 0, 0, 1} =
               ClientIP.from_peer_and_headers(
                 {10, 0, 0, 1},
                 ["198.51.100.23", "2001:db8::1"]
               )
    end

    test "skips invalid trailing entries rather than trusting spoofed ones" do
      Application.put_env(:personal_site, :trust_proxy_headers, true)

      assert {198, 51, 100, 23} =
               ClientIP.from_peer_and_headers(
                 {10, 0, 0, 1},
                 ["198.51.100.23, garbage"]
               )
    end
  end

  test "to_string/1 formats IPv4, IPv6 and falls back safely" do
    assert ClientIP.to_string({127, 0, 0, 1}) == "127.0.0.1"
    assert ClientIP.to_string("127.0.0.1") == "127.0.0.1"
    assert ClientIP.to_string(nil) == "unknown"
  end
end
