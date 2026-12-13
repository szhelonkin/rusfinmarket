require "test_helper"

class Moex::TradingScheduleTest < ActiveSupport::TestCase
  TIME_ZONE = "Europe/Moscow"

  StubClient = Class.new do
    attr_reader :calls

    def initialize(payload = nil, error: nil)
      @payload = payload
      @error = error
      @calls = []
    end

    def get_json(path, params = {})
      @calls << [ path, params ]
      raise @error if @error

      @payload
    end
  end

  test "reports an open weekend session" do
    status = load_status(now: "2026-12-13 14:42:00")

    assert status.available?
    assert status.open?
    assert_equal "weekend_session", status.current.type
    assert_equal "Дополнительная сессия выходного дня", status.current.title
    assert_equal "10:00–19:00", status.current.time_range
    assert_equal "morning_session", status.next_session.type
    assert_equal "2026-12-14 07:00", status.next_session.time_from.strftime("%Y-%m-%d %H:%M")
    assert_includes status.today_sessions.map(&:type), "weekend_session"
  end

  test "reports closed trading and the next session" do
    status = load_status(now: "2026-12-13 20:00:00")

    refute status.open?
    assert_nil status.current
    assert_equal "morning_session", status.next_session.type
  end

  test "filters sessions by board" do
    status = load_status(now: "2026-12-13 14:42:00", board: "RFUD")

    assert status.open?
    assert_equal "-", status.current.boardid
    refute_includes status.sessions.map(&:boardid), "ROPD"
  end

  test "returns an unavailable status when the schedule request fails" do
    client = StubClient.new(error: Moex::Client::Error.new("boom"))
    status = Moex::TradingSchedule.new(client: client, now: now("2026-12-13 14:42:00")).call

    refute status.available?
    refute status.open?
    assert_empty status.sessions
  end

  test "requests the futures engine schedule" do
    client = client()

    Moex::TradingSchedule.new(client: client, now: now("2026-12-13 14:42:00")).call

    path, params = client.calls.last
    assert_equal "/iss/engines/futures.json", path
    assert_equal "off", params[:"iss.meta"]
  end

  private

  def load_status(now:, board: nil)
    Moex::TradingSchedule.new(client: client(), now: now(now)).call(board: board)
  end

  def client
    StubClient.new(fixture_json("moex_futures_engine_schedule.json"))
  end

  def now(value)
    Time.find_zone!(TIME_ZONE).parse(value)
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
