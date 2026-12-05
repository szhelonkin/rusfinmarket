require "test_helper"

class Moex::DigitalCurrencyCandlesTest < ActiveSupport::TestCase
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

  test "returns daily candles sorted by date" do
    client = StubClient.new(fixture_json("moex_btcrub_tom_candles_2026_12_01_2026_12_04.json"))

    candles = load_candles(client)

    assert_equal 3, candles.size
    assert_equal [ Date.new(2026, 12, 1), Date.new(2026, 12, 2), Date.new(2026, 12, 3) ],
      candles.map(&:date)

    first = candles.first
    assert_equal 5_582_000, first.open
    assert_equal 5_582_000, first.high
    assert_equal 4_900_000, first.low
    assert_equal 5_050_000, first.close
    assert_equal 53_488, first.turnover

    assert_equal 186_950, candles.last.turnover
  end

  test "requests candles for the security and date range" do
    client = StubClient.new(fixture_json("moex_btcrub_tom_candles_2026_12_01_2026_12_04.json"))

    load_candles(client)

    path, params = client.calls.last
    assert_equal "/iss/engines/stock/markets/digital/securities/BTCRUB_TOM/candles.json", path
    assert_equal "2026-12-01", params[:from]
    assert_equal "2026-12-04", params[:till]
    assert_equal 24, params[:interval]
  end

  private

  def load_candles(client)
    Moex::DigitalCurrencyCandles.new(client: client).call(
      secid: "BTCRUB_TOM",
      from: Date.new(2026, 12, 1),
      till: Date.new(2026, 12, 4)
    )
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
