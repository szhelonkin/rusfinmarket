require "test_helper"

class OptionsHelperTest < ActionView::TestCase
  include TradingResultsHelper

  test "merges call and put quotes by strike in ascending order" do
    board = Moex::OptionBoard::Board.new(
      reference: nil,
      call_quotes: [
        quote(secid: "C3500", strike: 3500.0),
        quote(secid: "C3250", strike: 3250.0)
      ],
      put_quotes: [
        quote(secid: "P3250", strike: 3250.0),
        quote(secid: "P3000", strike: 3000.0)
      ]
    )

    rows = option_board_rows(board)

    assert_equal [ 3000.0, 3250.0, 3500.0 ], rows.map { |row| row[:strike] }
    assert_nil rows.first[:call]
    assert_nil rows.last[:put]
    assert_equal "C3250", rows.second[:call].secid
    assert_equal "P3250", rows.second[:put].secid
  end

  test "formats option series labels" do
    series = build_series

    assert_equal "16.12.2026 · квартальная · фьючерс AFZ6", option_series_label(series)
    assert_equal "квартальная серия · американская · маржируемая · базовый актив AFZ6",
      option_series_description(series)
  end

  test "labels spot series with the underlying asset" do
    series = build_series(underlying_asset: "SBER", on_spot: true)

    assert_equal "16.12.2026 · квартальная · спот SBER", option_series_label(series)
  end

  test "builds a row of six quote cells" do
    cells = Nokogiri::HTML.fragment(
      option_quote_cells(quote(secid: "C3250", strike: 3250.0), fair_value: build_fair_value(2050.0))
    )

    assert_equal 6, cells.css("td").size
    assert_match "2 082,00", cells.text
    assert_match "2 050,00", cells.text
    assert_match "110,0%", cells.text
    assert_match "150", cells.text
    assert_match "Модель: 2 050,00", cells.css("td")[1]["title"]
  end

  test "builds an open interest map from call and put positions" do
    board = Moex::OptionBoard::Board.new(
      reference: nil,
      call_quotes: [
        quote(secid: "C3250", strike: 3250.0, open_position: 120_000),
        quote(secid: "C3500", strike: 3500.0, open_position: 10_000)
      ],
      put_quotes: [
        quote(secid: "P3250", strike: 3250.0, open_position: 45_000)
      ]
    )

    svg = option_open_interest_map(board)

    assert_includes svg, "<svg"
    assert_includes svg, "Карта открытых позиций"
    assert_includes svg, "#059669"
    assert_includes svg, "#e11d48"
    assert_includes svg, "120 000"
    assert_includes svg, "45 000"
  end

  test "does not build an open interest map without open positions" do
    board = Moex::OptionBoard::Board.new(
      reference: nil,
      call_quotes: [ quote(secid: "C3250", strike: 3250.0, open_position: 0) ],
      put_quotes: []
    )

    assert_nil option_open_interest_map(board)
  end

  test "builds an underlying price chart with candles and the central strike" do
    svg = option_underlying_chart(candles, central_strike: 28_100.0)

    assert_includes svg, "<svg"
    assert_includes svg, "График цены базового актива"
    assert_includes svg, "#059669"
    assert_includes svg, "#e11d48"
    assert_includes svg, "Страйк 28 100"
    assert_includes svg, "02.12.2026"
    assert_includes svg, "объём 5 000"
  end

  test "does not build an underlying chart without candles" do
    assert_nil option_underlying_chart([])
  end

  test "summarizes the underlying price change" do
    summary = option_underlying_summary(candles)

    assert_equal 250.0, summary[:change]
    assert_in_delta 0.899, summary[:percent], 0.001
    assert_equal 28_300, summary[:high]
    assert_equal 27_750, summary[:low]
    assert_equal 28_050.0, summary[:close]
  end

  test "formats signed price changes" do
    assert_equal "+250", option_change(250.0)
    assert_equal "-12,5", option_change(-12.5)
    assert_match "—", option_change(nil)
  end

  private

  def build_fair_value(fair_price)
    Moex::OptionPricer::Price.new(
      fair_price: fair_price,
      intrinsic_value: 0.0,
      time_value: fair_price,
      forward_price: 3332.0,
      time_to_expiry: 30 / 365.0,
      d1: 0.1,
      d2: -0.2
    )
  end

  def candles
    [
      candle(date: Date.new(2026, 12, 1), open: 27_800, high: 28_100, low: 27_750, close: 28_000),
      candle(date: Date.new(2026, 12, 2), open: 28_000, high: 28_300, low: 27_900, close: 28_200, volume: 5_000),
      candle(date: Date.new(2026, 12, 3), open: 28_100, high: 28_250, low: 28_000, close: 28_050, volume: 6_100)
    ]
  end

  def candle(date:, open:, high:, low:, close:, volume: 4_200)
    Moex::UnderlyingCandles::Candle.new(
      date: date,
      open: open,
      high: high,
      low: low,
      close: close,
      turnover: 0,
      volume: volume
    )
  end

  def quote(secid:, strike:, open_position: 150)
    Moex::OptionBoard::Quote.new(
      secid: secid,
      strike: strike,
      theoretical_price: 2082.0,
      volatility: 110.0,
      last: 0,
      bid: 10.0,
      offer: 12.0,
      volume: 3,
      open_position: open_position
    )
  end

  def build_series(underlying_asset: "AFZ6", on_spot: false)
    Moex::OptionSeries::Series.new(
      name: "AFLT-12.26M161226XA",
      asset_code: "AFLT",
      underlying_asset: underlying_asset,
      expiration_date: Date.new(2026, 12, 16),
      series_type: "Q",
      exec_type: "A",
      margin_style: "M",
      central_strike: 3250.0,
      strike_from: 1000.0,
      strike_till: 6250.0,
      on_spot: on_spot
    )
  end
end
