defmodule PersonalSite.CursorsTest do
  use ExUnit.Case, async: true

  alias PersonalSite.Cursors

  describe "position/1" do
    test "accepts numbers within 0..100" do
      assert {:ok, zero} = Cursors.position(0)
      assert zero == 0.0
      assert {:ok, 42.5} = Cursors.position(42.5)
      assert {:ok, hundred} = Cursors.position(100)
      assert hundred == 100.0
    end

    test "rejects out of range, non-numeric and injectable values" do
      for value <- [-1, 101, "50", "0; background: url(x)", %{}, [], nil, true, 1.0e300] do
        assert :error = Cursors.position(value)
      end
    end
  end
end
