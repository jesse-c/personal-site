defmodule PersonalSiteWeb.PresenceTest do
  use ExUnit.Case, async: true

  alias PersonalSite.Cursors
  alias PersonalSiteWeb.Presence

  describe "combine_presence_changes/3" do
    test "adds a sanitised user on join" do
      joins = %{
        "socket-1" => %{
          metas: [%{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: "red;url(x)"}]
        }
      }

      assert [user] = Presence.combine_presence_changes([], joins, %{})
      assert user.socket_id == "socket-1"
      assert user.name == "alice"
      assert user.x == 10
      assert user.y == 20
      assert user.hsl == Cursors.get_hsl("alice")
    end

    test "replaces an existing user on join" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: Cursors.get_hsl("alice")}
      ]

      joins = %{
        "socket-1" => %{metas: [%{socket_id: "socket-1", x: 50, y: 60, name: "alice-updated"}]}
      }

      assert [user] = Presence.combine_presence_changes(users, joins, %{})
      assert user.name == "alice-updated"
      assert user.x == 50
      assert user.y == 60
    end

    test "drops invalid coordinates" do
      joins = %{
        "socket-1" => %{metas: [%{socket_id: "socket-1", name: "alice", x: "red;url(x)", y: %{}}]}
      }

      assert [user] = Presence.combine_presence_changes([], joins, %{})
      assert user.x == nil
      assert user.y == nil
    end

    test "removes a user on leave" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: Cursors.get_hsl("alice")},
        %{socket_id: "socket-2", x: 30, y: 40, name: "bob", hsl: Cursors.get_hsl("bob")}
      ]

      leaves = %{"socket-1" => %{metas: [%{}]}}

      assert [user] = Presence.combine_presence_changes(users, %{}, leaves)
      assert user.socket_id == "socket-2"
    end

    test "handles simultaneous joins and leaves" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: Cursors.get_hsl("alice")}
      ]

      joins = %{"socket-2" => %{metas: [%{socket_id: "socket-2", x: 50, y: 60, name: "bob"}]}}
      leaves = %{"socket-1" => %{metas: [%{}]}}

      assert [user] = Presence.combine_presence_changes(users, joins, leaves)
      assert user.socket_id == "socket-2"
      assert user.name == "bob"
    end

    test "handles empty joins and leaves" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: Cursors.get_hsl("alice")}
      ]

      assert Presence.combine_presence_changes(users, %{}, %{}) == users
    end

    test "retains known coordinates when a join arrives without them" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: Cursors.get_hsl("alice")}
      ]

      joins = %{"socket-1" => %{metas: [%{name: "alice", x: nil, y: nil}]}}

      assert [user] = Presence.combine_presence_changes(users, joins, %{})
      assert user.x == 10
      assert user.y == 20
    end
  end
end
