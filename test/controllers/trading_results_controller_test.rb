require "test_helper"

class TradingResultsControllerTest < ActionDispatch::IntegrationTest
  test "renders trading results and the price chart for the selected date" do
    with_services(results: [ build_result ], candles: build_candles) do
      get trading_results_path, params: { date: "2026-12-03" }
    end

    assert_response :success
    assert_select "h1", text: /Итоги торгов Bitcoin/
    assert_select "h2", text: /История цены и оборота/
    assert_select "td", text: /BTC\/RUB · TOM/
    assert_select "td", text: /186 950/
    assert_select "svg", count: 1
    assert_select "svg title", count: 2
  end

  test "renders an empty state when there is no data" do
    with_services(results: [], candles: []) do
      get trading_results_path, params: { date: "2026-12-05" }
    end

    assert_response :success
    assert_select "p", text: /За эту дату данных нет/
    assert_select "p", text: /Нет свечей за выбранный период/
  end

  test "falls back to a valid chart instrument" do
    calls = []

    with_services(results: [ build_result ], candles: build_candles, calls: calls) do
      get trading_results_path, params: { date: "2026-12-03", instrument: "DOGE", period: "999" }
    end

    assert_response :success
    assert_equal "BTCRUB_TOM", calls.last[:secid]
    assert_select "h2", text: /История цены и оборота/
  end

  private

  def with_services(results:, candles:, calls: [])
    with_stubbed_new(Moex::DigitalCurrencyResults, service_with(results)) do
      with_stubbed_new(Moex::DigitalCurrencyCandles, candles_service(candles, calls: calls)) do
        yield
      end
    end
  end

  def with_stubbed_new(klass, replacement)
    original = klass.method(:new)
    klass.define_singleton_method(:new) { |*| replacement }
    yield
  ensure
    klass.define_singleton_method(:new, original)
  end

  def service_with(results)
    Object.new.tap do |service|
      service.define_singleton_method(:call) { |date:| results }
    end
  end

  def candles_service(candles, calls: [])
    Object.new.tap do |service|
      service.define_singleton_method(:call) do |secid:, from:, till:|
        calls << { secid: secid, from: from, till: till }
        candles
      end
    end
  end

  def build_result
    Moex::DigitalCurrencyResults::Result.new(
      secid: "BTCRUB_TOM",
      title: "BTC/RUB · TOM",
      boardid: "DCTS",
      boardname: "Т+ Цифровые валюты",
      currency: "SUR",
      open: 5_000_000,
      low: 4_850_000,
      high: 5_000_000,
      close: 4_850_000,
      legal_close: 4_920_000,
      waprice: 4_920_000,
      last: 4_850_000,
      bid: nil,
      offer: nil,
      turnover: 186_950,
      volume: 0
    )
  end

  def build_candles
    [
      build_candle(date: Date.new(2026, 12, 1), open: 5_582_000, high: 5_582_000, low: 4_900_000, close: 5_050_000, turnover: 53_488),
      build_candle(date: Date.new(2026, 12, 3), open: 5_000_000, high: 5_000_000, low: 4_850_000, close: 4_850_000, turnover: 186_950)
    ]
  end

  def build_candle(date:, open:, high:, low:, close:, turnover:)
    Moex::DigitalCurrencyCandles::Candle.new(
      date: date,
      open: open,
      high: high,
      low: low,
      close: close,
      turnover: turnover,
      volume: 0
    )
  end
end
