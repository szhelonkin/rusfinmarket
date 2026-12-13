require "test_helper"

class Moex::FutureResultsTest < ActiveSupport::TestCase
  StubClient = Class.new do
    attr_reader :calls

    def initialize(pages)
      @pages = pages
      @calls = []
    end

    def get_json(path, params = {})
      @calls << [ path, params ]
      @pages.fetch(params[:start]) { empty_payload }
    end

    private

    def empty_payload
      { "history" => { "columns" => Moex::FutureResults::COLUMNS, "data" => [] } }
    end
  end

  test "returns traded futures sorted by turnover" do
    results = load_results(pages: { 0 => fixture_json("moex_futures_history_2026_12_11.json") })

    assert_equal %w[BRF7 SRZ6], results.map(&:secid)

    first = results.first
    assert_equal "BR-1.27", first.title
    assert_equal "BR", first.asset_code
    assert_equal Date.new(2026, 12, 11), first.trade_date
    assert_equal 84.5, first.open
    assert_equal 84.2, first.low
    assert_equal 85.0, first.high
    assert_equal 84.92, first.close
    assert_equal 85.25, first.settle_price
    assert_equal 84.7, first.waprice
    assert_equal 0.42, first.change_percent
    assert_equal 61_129_451_061.72, first.turnover
    assert_equal 858_253, first.volume
    assert_equal 723_414, first.open_position
    assert_equal 120_000, first.num_trades
  end

  test "requests history for the date with the first page" do
    client = client(pages: { 0 => fixture_json("moex_futures_history_2026_12_11.json") })

    Moex::FutureResults.new(client: client).call(date: Date.new(2026, 12, 11))

    path, params = client.calls.first
    assert_equal "/iss/history/engines/futures/markets/forts/securities.json", path
    assert_equal "2026-12-11", params[:date]
    assert_equal 0, params[:start]
    assert_equal "history", params[:"iss.only"]
    assert_equal Moex::FutureResults::COLUMNS.join(","), params[:"history.columns"]
  end

  test "walks all pages until the last page" do
    first_page = page_of(100, prefix: "A")
    second_page = page_of(1, prefix: "B")
    client = client(pages: { 0 => first_page, 100 => second_page })

    results = Moex::FutureResults.new(client: client).call(date: Date.new(2026, 12, 11))

    assert_equal 101, results.size
    assert_equal [ 0, 100 ], client.calls.map { |_, params| params[:start] }
  end

  test "returns an empty array when there are no trades" do
    payload = {
      "history" => {
        "columns" => Moex::FutureResults::COLUMNS,
        "data" => [ [ "RFUD", "2026-12-12", "SRZ6", "SBRF-12.26", "SBRF", 0, 0, 0, 0, 0, 0, 0, 0, 708, 0, 0 ] ]
      }
    }

    results = load_results(pages: { 0 => payload })

    assert_empty results
  end

  private

  def load_results(pages:)
    Moex::FutureResults.new(client: client(pages: pages)).call(date: Date.new(2026, 12, 11))
  end

  def client(pages:)
    StubClient.new(pages)
  end

  def page_of(size, prefix:)
    rows = size.times.map do |index|
      [
        "RFUD", "2026-12-11", "#{prefix}#{index}", "#{prefix}-#{index}", "TEST",
        100.0, 90.0, 110.0, 105.0, 104.0, 103.0, size - index, 10, 100, 1, 1.0
      ]
    end

    { "history" => { "columns" => Moex::FutureResults::COLUMNS, "data" => rows } }
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
