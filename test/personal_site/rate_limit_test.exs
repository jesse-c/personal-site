defmodule PersonalSite.RateLimitTest do
  use ExUnit.Case, async: true

  alias PersonalSite.RateLimit

  test "buckets are isolated per feature" do
    ip = "203.0.113.#{System.unique_integer([:positive])}"

    for _ <- 1..10 do
      RateLimit.hit("shoutbox:#{ip}", :timer.minutes(10), 10)
    end

    assert {:deny, _} = RateLimit.hit("shoutbox:#{ip}", :timer.minutes(10), 10)
    assert {:allow, _} = RateLimit.hit("mcp:#{ip}", :timer.minutes(10), 10)
    assert {:allow, _} = RateLimit.hit("dupe_check:#{ip}", :timer.minutes(10), 10)
  end
end
