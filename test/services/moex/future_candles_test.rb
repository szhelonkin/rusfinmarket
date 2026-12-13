require "test_helper"

class Moex::FutureCandlesTest < ActiveSupport::TestCase
  StubClient = Class.new do
    attr_reader :calls

    def initialize(payload)
      @payload = payload
      @calls = []
    end

    def get_json(path, params = {})
      @calls << [ path, params ]
      @payload
    end
  end

  test "returns daily futures candles sorted by date" do
    candles = load_candles(client())

    assert_equal [ Date.new(2026, 12, 9), Date.new(2026, 12, 10), Date.new(2026, 12, 11) ],
      candles.map(&:date)

    first = candles.first
    assert_equal 27_600, first.open
    assert_equal 27_750, first.high
    assert_equal 27_500, first.low
    assert_equal 27_700, first.close
    assert_equal 3_500, first.volume
    assert_equal 0, first.turnover
  end

  test "requests futures candles for the contract and date range" do
    client = client()

    load_candles(client)

    path, params = client.calls.last
    assert_equal "/iss/engines/futures/markets/forts/securities/SRZ6/candles.json", path
    assert_equal "2026-12-09", params[:from]
    assert_equal "2026-12-11", params[:till]
    assert_equal 24, params[:interval]
  end

  private

  def load_candles(client)
    Moex::FutureCandles.new(client: client).call(
      secid: "SRZ6",
      from: Date.new(2026, 12, 9),
      till: Date.new(2026, 12, 11)
    )
  end

  def client
    StubClient.new(fixture_json("moex_srz6_futures_candles_2026_12_09_2026_12_11.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
