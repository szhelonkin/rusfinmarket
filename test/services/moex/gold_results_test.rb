require "test_helper"

class Moex::GoldResultsTest < ActiveSupport::TestCase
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

  test "returns the main-board gold result for the requested date" do
    result = load_results.first

    assert_equal "GLDRUB_TOM", result.secid
    assert_equal "GLD/RUB · TOM", result.title
    assert_equal "CETS", result.boardid
    assert_equal "Валютный рынок", result.boardname
    assert_equal "SUR", result.currency
    assert_equal 10036.5, result.open
    assert_equal 9920.0, result.low
    assert_equal 10163.0, result.high
    assert_equal 9944.5, result.close
    assert_equal 10048.05, result.waprice
    assert_nil result.turnover
  end

  test "requests the gold history for the requested date" do
    client = client()

    Moex::GoldResults.new(client: client).call(date: Date.new(2026, 12, 10))

    path, params = client.calls.last
    assert_equal "/iss/history/engines/currency/markets/selt/securities/GLDRUB_TOM.json", path
    assert_equal "2026-12-10", params[:from]
    assert_equal "2026-12-10", params[:till]
    assert_equal "off", params[:"iss.meta"]
  end

  test "returns an empty array when the date has no gold trades" do
    empty = { "history" => { "columns" => [], "data" => [] } }
    client = StubClient.new(empty)

    assert_empty Moex::GoldResults.new(client: client).call(date: Date.new(2026, 12, 12))
  end

  private

  def load_results
    Moex::GoldResults.new(client: client()).call(date: Date.new(2026, 12, 10))
  end

  def client
    StubClient.new(fixture_json("moex_gold_history_2026_12_10.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
