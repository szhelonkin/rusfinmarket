require "test_helper"

class TradingResultsControllerTest < ActionDispatch::IntegrationTest
  test "renders trading results and the price chart for the selected date" do
    with_services(results: [ build_result ], candles: build_candles) do
      get trading_results_path, params: { date: "2026-12-03" }
    end

    assert_response :success
    assert_select "h1", text: /Итоги торгов/
    assert_select "h2", text: /История цены и оборота/
    assert_select "td", text: /BTC\/RUB · TOM/
    assert_select "select[name=instrument] option", text: /GLD\/RUB · TOM/
    assert_select "td", text: /186 950/
    assert_select "svg", count: 1
    assert_select "svg title", count: 2
  end

  test "renders gold results and the currency chart" do
    currency_calls = []

    with_services(
      results: [],
      candles: [],
      gold_results: [ build_gold_result ],
      currency_candles: build_gold_candles,
      currency_calls: currency_calls
    ) do
      get trading_results_path, params: { date: "2026-12-10", instrument: "GLDRUB_TOM" }
    end

    assert_response :success
    assert_select "td", text: /GLD\/RUB · TOM/
    assert_select "td", text: /10 048,05/
    assert_select "svg", count: 1
    assert_equal "GLDRUB_TOM", currency_calls.last[:secid]
    assert_equal Date.new(2026, 11, 11), currency_calls.last[:from]
    assert_equal Date.new(2026, 12, 10), currency_calls.last[:till]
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

  def with_services(results:, candles:, calls: [], gold_results: [], currency_candles: [], currency_calls: [])
    with_stubbed_new(Moex::DigitalCurrencyResults, service_with(results)) do
      with_stubbed_new(Moex::GoldResults, service_with(gold_results)) do
        with_stubbed_new(Moex::DigitalCurrencyCandles, candles_service(candles, calls: calls)) do
          with_stubbed_new(Moex::CurrencyCandles, candles_service(currency_candles, calls: currency_calls)) do
            yield
          end
        end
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

  def build_gold_result
    Moex::TradingResult.new(
      secid: "GLDRUB_TOM",
      title: "GLD/RUB · TOM",
      boardid: "CETS",
      boardname: "Валютный рынок",
      currency: "SUR",
      open: 10_036.5,
      low: 9_920.0,
      high: 10_163.0,
      close: 9_944.5,
      legal_close: nil,
      waprice: 10_048.05,
      last: nil,
      bid: nil,
      offer: nil,
      turnover: nil,
      volume: nil
    )
  end

  def build_gold_candles
    [
      Moex::CurrencyCandles::Candle.new(
        date: Date.new(2026, 12, 9),
        open: 10_044.0,
        high: 10_110.0,
        low: 9_980.0,
        close: 10_077.5,
        turnover: nil,
        volume: nil
      ),
      Moex::CurrencyCandles::Candle.new(
        date: Date.new(2026, 12, 10),
        open: 10_036.5,
        high: 10_163.0,
        low: 9_920.0,
        close: 9_944.5,
        turnover: nil,
        volume: nil
      )
    ]
  end
end
