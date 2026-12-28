defmodule PersonalSite.ClientIPTest do
  use ExUnit.Case, async: false

  alias PersonalSite.ClientIP

  describe "from_peer_and_headers/2" do
    test "returns the peer when the header is missing or invalid" do
      assert {10, 0, 0, 1} = ClientIP.from_peer_and_headers({10, 0, 0, 1}, [])
      assert {10, 0, 0, 1} = ClientIP.from_peer_and_headers({10, 0, 0, 1}, ["not-an-ip"])
    end

    test "takes the rightmost IP from x-forwarded-for" do
      assert {203, 0, 113, 7} =
               ClientIP.from_peer_and_headers(
                 {10, 0, 0, 1},
                 ["198.51.100.23, 203.0.113.7"]
               )
    end

    test "handles multiple header values and IPv6" do
      assert {0x2001, 0xDB8, 0, 0, 0, 0, 0, 1} =
               ClientIP.from_peer_and_headers(
                 {10, 0, 0, 1},
                 ["198.51.100.23", "2001:db8::1"]
               )
    end

    test "skips invalid trailing entries rather than trusting spoofed ones" do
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
