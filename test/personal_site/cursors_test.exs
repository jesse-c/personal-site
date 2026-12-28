defmodule PersonalSite.CursorsTest do
  use ExUnit.Case, async: true

  alias PersonalSite.Cursors

  describe "position/1" do
    test "accepts numbers within 0..100" do
      for value <- [0, 42.5, 100] do
        assert {:ok, ^value} = Cursors.position(value)
      end
    end

    test "rejects out of range, non-numeric and injectable values" do
      for value <- [-1, 101, "50", "0; background: url(x)", %{}, [], nil, true, 1.0e300] do
        assert :error = Cursors.position(value)
      end
    end
  end

  describe "view/1" do
    test "builds a safe view from valid metadata" do
      view = Cursors.view(%{name: "alice", x: 10.5, y: 90}, "abc")

      assert view.socket_id == "abc"
      assert view.name == "alice"
      assert view.x == 10.5
      assert view.y == 90
      assert view.hsl == Cursors.get_hsl("alice")
    end

    test "drops invalid coordinates and derives hsl from the name" do
      view =
        Cursors.view(
          %{
            name: "alice",
            x: "red; background:url(x)",
            y: %{},
            hsl: "red; background:url(x)"
          },
          "abc"
        )

      assert view.x == nil
      assert view.y == nil
      assert view.hsl == Cursors.get_hsl("alice")
      refute String.contains?(view.hsl, "url")
    end

    test "falls back on malformed names" do
      assert Cursors.view(%{name: %{}, hsl: "red"}, "abc") == %{
               socket_id: "abc",
               name: "",
               hsl: Cursors.get_hsl(""),
               x: nil,
               y: nil
             }
    end
  end
end
