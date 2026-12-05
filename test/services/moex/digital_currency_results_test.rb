require "test_helper"

class Moex::DigitalCurrencyResultsTest < ActiveSupport::TestCase
  StubClient = Class.new do
    attr_reader :calls

    def initialize(history:, candles: {})
      @history = history
      @candles = candles
      @calls = []
    end

    def get_json(path, params = {})
      @calls << [ path, params ]
      return @history unless path.include?("/candles")

      secid = path[%r{/securities/([^/]+)/candles}, 1]
      @candles.fetch(secid) { empty_candles }
    end

    private

    def empty_candles
      { "candles" => { "columns" => %w[open close high low value volume begin end], "data" => [] } }
    end
  end

  test "returns main-board bitcoin results for the requested date" do
    client = StubClient.new(history: fixture_json("moex_digital_history_2026_12_03.json"))

    results = Moex::DigitalCurrencyResults.new(client: client)
      .call(date: Date.new(2026, 12, 3))

    assert_equal %w[BTCRUB_TOD BTCRUB_TOM], results.map(&:secid)

    tom = results.last
    assert_equal "BTC/RUB · TOM", tom.title
    assert_equal "DCTS", tom.boardid
    assert_equal "SUR", tom.currency
    assert_equal 5_000_000, tom.open
    assert_equal 4_850_000, tom.low
    assert_equal 5_000_000, tom.high
    assert_equal 4_850_000, tom.close
    assert_equal 4_920_000, tom.legal_close
    assert_equal 4_920_000, tom.waprice
    assert_equal 4_850_000, tom.last
  end

  test "requests history for the date and turnover candles per instrument" do
    client = StubClient.new(history: fixture_json("moex_digital_history_2026_12_03.json"))

    Moex::DigitalCurrencyResults.new(client: client).call(date: Date.new(2026, 12, 3))

    history_call = client.calls.find { |path, _| path == Moex::DigitalCurrencyResults::HISTORY_PATH }
    assert_equal "2026-12-03", history_call.last[:date]

    candle_calls = client.calls.select { |path, _| path.include?("/candles") }
    assert_equal %w[BTCRUB_TOD BTCRUB_TOM], candle_calls.map { |path, _| path[%r{/securities/([^/]+)/candles}, 1] }
  end

  test "attaches daily turnover from candles" do
    client = StubClient.new(
      history: fixture_json("moex_digital_history_2026_12_03.json"),
      candles: {
        "BTCRUB_TOM" => fixture_json("moex_btcrub_tom_candles_2026_12_03.json")
      }
    )

    results = Moex::DigitalCurrencyResults.new(client: client)
      .call(date: Date.new(2026, 12, 3))

    assert_nil results.find { |result| result.secid == "BTCRUB_TOD" }.turnover
    assert_equal 186_950, results.find { |result| result.secid == "BTCRUB_TOM" }.turnover
  end

  test "returns an empty array when the date has no bitcoin results" do
    client = StubClient.new(history: { "history" => { "columns" => [], "data" => [] } })

    assert_empty Moex::DigitalCurrencyResults.new(client: client)
      .call(date: Date.new(2026, 12, 5))
  end

  private

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
