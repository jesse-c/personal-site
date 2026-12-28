defmodule PersonalSite.ShoutboxTest do
  use ExUnit.Case, async: false

  alias PersonalSite.Shoutbox
  alias PersonalSite.Shoutbox.Shout

  setup do
    Shoutbox.clear()
    :ok
  end

  describe "Shout.new/3" do
    test "trims and caps the message" do
      assert {:ok, shout} = Shout.new("John", DateTime.utc_now(), "  hello  ")
      assert shout.message == "hello"
    end

    test "returns :error for empty or invalid input" do
      assert :error = Shout.new("John", DateTime.utc_now(), "   ")
      assert :error = Shout.new("John", DateTime.utc_now(), %{})
      assert :error = Shout.new("John", "not a datetime", "hello")
      assert :error = Shout.new(nil, DateTime.utc_now(), "hello")
    end
  end

  describe "Shout.decode/1" do
    test "decodes encoded shouts" do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      shout = %Shout{name: "John", message: "hello", timestamp: timestamp}
      assert {:ok, json} = Shout.encode(shout)
      assert {:ok, decoded} = Shout.decode(json)
      assert decoded == shout
    end

    test "returns :error for malformed payloads without creating atoms" do
      assert :error = Shout.decode("not json")
      assert :error = Shout.decode(~s({"foo": 1}))
      assert :error = Shout.decode(~s({"name": "a", "message": "b", "timestamp": "nope"}))
      assert :error = Shout.decode(nil)
    end
  end

  describe "new/3" do
    test "ignores empty messages without crashing" do
      assert :ok = Shoutbox.new("John", DateTime.utc_now(), "   ")
      assert Shoutbox.list() == []
    end

    test "ignores non-binary messages without crashing" do
      assert :ok = Shoutbox.new("John", DateTime.utc_now(), %{})
      assert :ok = Shoutbox.new("John", DateTime.utc_now(), nil)
      assert Shoutbox.list() == []
    end
  end
end
