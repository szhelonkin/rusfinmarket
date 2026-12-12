require "test_helper"

class Moex::CurrencyCandlesTest < ActiveSupport::TestCase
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

  test "returns daily currency candles sorted by date" do
    candles = load_candles(client())

    assert_equal [ Date.new(2026, 12, 8), Date.new(2026, 12, 9), Date.new(2026, 12, 10) ],
      candles.map(&:date)

    first = candles.first
    assert_equal 10172.0, first.open
    assert_equal 10230.0, first.high
    assert_equal 9993.0, first.low
    assert_equal 10106.0, first.close
    assert_nil first.turnover
  end

  test "requests currency candles for the security and date range" do
    client = client()

    load_candles(client)

    path, params = client.calls.last
    assert_equal "/iss/engines/currency/markets/selt/securities/GLDRUB_TOM/candles.json", path
    assert_equal "2026-12-08", params[:from]
    assert_equal "2026-12-10", params[:till]
    assert_equal 24, params[:interval]
  end

  private

  def load_candles(client)
    Moex::CurrencyCandles.new(client: client).call(
      secid: "GLDRUB_TOM",
      from: Date.new(2026, 12, 8),
      till: Date.new(2026, 12, 10)
    )
  end

  def client
    StubClient.new(fixture_json("moex_gldrub_tom_candles_2026_12_08_2026_12_10.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
