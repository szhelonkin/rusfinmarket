require "test_helper"

class Moex::UnderlyingCandlesTest < ActiveSupport::TestCase
  StubClient = Class.new do
    attr_reader :calls

    def initialize(payload, calls: [])
      @payload = payload
      @calls = calls
    end

    def get_json(path, params = {})
      @calls << [ path, params ]
      @payload
    end
  end

  test "returns daily candles sorted by date" do
    candles = load_candles(client())

    assert_equal 3, candles.size
    assert_equal [ Date.new(2026, 12, 1), Date.new(2026, 12, 2), Date.new(2026, 12, 3) ],
      candles.map(&:date)

    first = candles.first
    assert_equal 27800, first.open
    assert_equal 28100, first.high
    assert_equal 27750, first.low
    assert_equal 28000, first.close
    assert_equal 4200, first.volume

    assert_equal 6100, candles.last.volume
  end

  test "requests futures candles for the underlying asset" do
    client = client()

    load_candles(client)

    path, params = client.calls.last
    assert_equal "/iss/engines/futures/markets/forts/securities/SRZ6/candles.json", path
    assert_equal "2026-12-01", params[:from]
    assert_equal "2026-12-04", params[:till]
    assert_equal 24, params[:interval]
  end

  test "requests share candles for a spot underlying" do
    client = client()

    Moex::UnderlyingCandles.new(client: client).call(
      secid: "SBER",
      underlying_type: "S",
      from: Date.new(2026, 12, 1),
      till: Date.new(2026, 12, 4)
    )

    path, = client.calls.last
    assert_equal "/iss/engines/stock/markets/shares/securities/SBER/candles.json", path
  end

  test "returns no candles for an unknown underlying type" do
    client = client()

    candles = Moex::UnderlyingCandles.new(client: client).call(
      secid: "UNKNOWN",
      underlying_type: "X",
      from: Date.new(2026, 12, 1),
      till: Date.new(2026, 12, 4)
    )

    assert_empty candles
    assert_empty client.calls
  end

  private

  def load_candles(client)
    Moex::UnderlyingCandles.new(client: client).call(
      secid: "SRZ6",
      underlying_type: "F",
      from: Date.new(2026, 12, 1),
      till: Date.new(2026, 12, 4)
    )
  end

  def client
    StubClient.new(fixture_json("moex_srz6_candles_2026_12_01_2026_12_04.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
