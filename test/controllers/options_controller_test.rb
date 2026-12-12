require "test_helper"

class OptionsControllerTest < ActionDispatch::IntegrationTest
  test "renders the option board for the selected series" do
    calls = []
    candle_calls = []

    with_options_services(board_calls: calls, candles_calls: candle_calls) do
      get options_path, params: { asset: "AFLT", series: "AFLT-12.26M161226XA" }
    end

    assert_response :success
    assert_select "h1", text: /Опционы/
    assert_select "h2", text: /Серия AFLT-12.26M161226XA/
    assert_select "h2", text: /График базового актива/
    assert_select "h2", text: /Доска опционов/
    assert_select "h2", text: /Карта открытых позиций/
    assert_select "svg[role=img][aria-label='График цены базового актива']", count: 1
    assert_select "svg[role=img][aria-label='Карта открытых позиций']", count: 1
    assert_select "th", text: "Модель", count: 2
    assert_select "td[title^='Модель:']", count: 3
    assert_select "p", text: /Модель: Black–76/
    assert_select "p", text: /Не является инвестиционной рекомендацией/
    assert_select "td", text: /2 082,00/
    assert_select "td", text: /1 250/
    assert_select "p", text: /3 332,00/
    assert_equal "AFZ6", calls.last[:asset]
    assert_equal Date.new(2026, 12, 16), calls.last[:expiration_date]
    assert_equal "AFZ6", candle_calls.last[:secid]
    assert_equal "F", candle_calls.last[:underlying_type]
    assert_equal 89, (candle_calls.last[:till] - candle_calls.last[:from]).to_i
  end

  test "falls back to the default asset and the first series" do
    calls = []
    candle_calls = []

    with_options_services(
      board: build_board(underlying_asset: "SRZ6"),
      board_calls: calls,
      candles_calls: candle_calls,
      assets: [ build_asset(code: "SBRF", title: "Сбербанк"), build_asset(code: "AFLT") ],
      series: [
        build_series(name: "SBRF-FUT", asset_code: "SBRF", underlying_asset: "SRZ6", expiration_date: Date.new(2026, 12, 16)),
        build_series(name: "SBRF-SPOT", asset_code: "SBRF", underlying_asset: "SBER", expiration_date: Date.new(2026, 12, 23))
      ]
    ) do
      get options_path, params: { asset: "UNKNOWN", series: "UNKNOWN", period: "999" }
    end

    assert_response :success
    assert_equal "SRZ6", calls.last[:asset]
    assert_equal Date.new(2026, 12, 16), calls.last[:expiration_date]
    assert_equal "SRZ6", candle_calls.last[:secid]
    assert_select "select[name=asset] option[selected]", text: /SBRF/
    assert_select "select[name=period] option[selected]", text: /90 дней/
  end

  test "renders an empty state when there are no traded series" do
    with_options_services(series: []) do
      get options_path
    end

    assert_response :success
    assert_select "p", text: /Нет доступных базовых активов/
  end

  test "shows an error when the MOEX API is unavailable" do
    failing_series = Object.new
    failing_series.define_singleton_method(:call) { |**| raise Moex::Client::Error, "MOEX API недоступен" }

    with_stubbed_new(Moex::OptionSeries, failing_series) do
      with_stubbed_new(Moex::OptionAssets, assets_service([])) do
        with_stubbed_new(Moex::OptionBoard, board_service(build_board, [])) do
          with_stubbed_new(Moex::OptionVolumes, volumes_service_stub([])) do
            with_stubbed_new(Moex::UnderlyingCandles, candles_service_stub(build_candles, [])) do
              get options_path
            end
          end
        end
      end
    end

    assert_response :success
    assert_select "div[role=alert]", text: /MOEX API недоступен/
  end

  test "still renders the board when volumes are unavailable" do
    failing_volumes = Object.new
    failing_volumes.define_singleton_method(:call) { |**| raise Moex::Client::Error, "volumes" }

    with_options_services(volumes_service: failing_volumes) do
      get options_path, params: { asset: "AFLT", series: "AFLT-12.26M161226XA" }
    end

    assert_response :success
    assert_select "h2", text: /Доска опционов/
  end

  test "still renders the board when the underlying candles are unavailable" do
    failing_candles = Object.new
    failing_candles.define_singleton_method(:call) { |**| raise Moex::Client::Error, "candles" }

    with_options_services(candles_service: failing_candles) do
      get options_path, params: { asset: "AFLT", series: "AFLT-12.26M161226XA" }
    end

    assert_response :success
    assert_select "p", text: /Не удалось загрузить график базового актива/
    assert_select "h2", text: /Доска опционов/
  end

  private

  def with_options_services(
    assets: [ build_asset(code: "AFLT") ],
    series: [ build_series ],
    board: build_board,
    volumes: [ build_volume ],
    candles: build_candles,
    board_calls: [],
    candles_calls: [],
    volumes_service: nil,
    candles_service: nil
  )
    with_stubbed_new(Moex::OptionAssets, assets_service(assets)) do
      with_stubbed_new(Moex::OptionSeries, series_service(series)) do
        with_stubbed_new(Moex::OptionBoard, board_service(board, board_calls)) do
          with_stubbed_new(Moex::OptionVolumes, volumes_service || volumes_service_stub(volumes)) do
            with_stubbed_new(Moex::UnderlyingCandles, candles_service || candles_service_stub(candles, candles_calls)) do
              yield
            end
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

  def assets_service(assets)
    Object.new.tap do |service|
      service.define_singleton_method(:call) { assets }
    end
  end

  def series_service(series)
    Object.new.tap do |service|
      service.define_singleton_method(:call) { |**| series }
    end
  end

  def board_service(board, calls)
    Object.new.tap do |service|
      service.define_singleton_method(:call) do |asset:, expiration_date:|
        calls << { asset: asset, expiration_date: expiration_date }
        board
      end
    end
  end

  def volumes_service_stub(volumes)
    Object.new.tap do |service|
      service.define_singleton_method(:call) { |**| volumes }
    end
  end

  def candles_service_stub(candles, calls)
    Object.new.tap do |service|
      service.define_singleton_method(:call) do |secid:, underlying_type:, from:, till:|
        calls << { secid: secid, underlying_type: underlying_type, from: from, till: till }
        candles
      end
    end
  end

  def build_asset(code: "AFLT", title: "Аэрофлот")
    Moex::OptionAssets::Asset.new(code: code, title: title, trade_date: Date.new(2026, 12, 7))
  end

  def build_series(
    name: "AFLT-12.26M161226XA",
    asset_code: "AFLT",
    underlying_asset: "AFZ6",
    expiration_date: Date.new(2026, 12, 16)
  )
    Moex::OptionSeries::Series.new(
      name: name,
      asset_code: asset_code,
      underlying_asset: underlying_asset,
      expiration_date: expiration_date,
      series_type: "Q",
      exec_type: "A",
      margin_style: "M",
      central_strike: 3250.0,
      strike_from: 1000.0,
      strike_till: 6250.0,
      on_spot: false
    )
  end

  def build_board(underlying_asset: "AFZ6")
    Moex::OptionBoard::Board.new(
      reference: Moex::OptionBoard::Reference.new(
        central_strike: 3250.0,
        underlying_asset: underlying_asset,
        underlying_type: "F",
        underlying_price: 3332.0,
        last_delivery_date: Date.new(2026, 12, 16)
      ),
      call_quotes: [
        build_quote(secid: "AF1250BL6", strike: 1250.0, theoretical_price: 2082.0),
        build_quote(secid: "AF3500BL6", strike: 3500.0, theoretical_price: 1200.5)
      ],
      put_quotes: [
        build_quote(secid: "AF1250BX6", strike: 1250.0, theoretical_price: 1.0)
      ]
    )
  end

  def build_quote(secid:, strike:, theoretical_price:, volatility: 110.0, bid: 10.0, offer: 12.0, volume: 3, open_position: 150)
    Moex::OptionBoard::Quote.new(
      secid: secid,
      strike: strike,
      theoretical_price: theoretical_price,
      volatility: volatility,
      last: 0,
      bid: bid,
      offer: offer,
      volume: volume,
      open_position: open_position
    )
  end

  def build_volume
    Moex::OptionVolumes::Volume.new(
      expiration_date: Date.new(2026, 12, 16),
      series_type: "Q",
      turnover: 123_456.0,
      volume: 42,
      open_position: 250,
      open_position_change: 0,
      trade_date: Date.new(2026, 12, 7)
    )
  end

  def build_candles
    [
      build_candle(date: Date.new(2026, 12, 14), open: 3300, high: 3340, low: 3280, close: 3310),
      build_candle(date: Date.new(2026, 12, 15), open: 3310, high: 3360, low: 3290, close: 3332)
    ]
  end

  def build_candle(date:, open:, high:, low:, close:)
    Moex::UnderlyingCandles::Candle.new(
      date: date,
      open: open,
      high: high,
      low: low,
      close: close,
      turnover: 0,
      volume: 1_000
    )
  end
end
