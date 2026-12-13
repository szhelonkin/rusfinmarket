require "test_helper"

class FuturesControllerTest < ActionDispatch::IntegrationTest
  test "renders futures results, contract details and the price chart" do
    calls = []

    with_services(
      results: [ build_result(secid: "BRF7", title: "BR-1.27", turnover: 61_129_451_061.72), build_result ],
      contract: build_contract,
      candles: build_candles,
      calls: calls
    ) do
      get futures_path, params: { date: "2026-12-11", instrument: "SRZ6", period: "90" }
    end

    assert_response :success
    assert_select "h1", text: /Фьючерсы/
    assert_select "h2", text: /SBRF-12.26/
    assert_select "select[name=instrument] option", text: /SBRF-12.26 · SRZ6/
    assert_select "td", text: /BR-1.27/
    assert_select "dd", text: /4 746,51/
    assert_select "h2", text: /История цены/
    assert_select "span", text: /Торги открыты/
    assert_select "span", text: /Дополнительная сессия выходного дня/
    assert_select "span", text: /10:00–19:00/
    assert_select "span", text: /открыто до 19:00/, minimum: 1
    assert_select "svg", count: 1
    assert_equal "SRZ6", calls.last[:secid]
    assert_equal Date.new(2026, 9, 13), calls.last[:from]
    assert_equal Date.new(2026, 12, 11), calls.last[:till]
  end

  test "falls back to the first traded contract for an unknown instrument" do
    calls = []

    with_services(
      results: [ build_result(secid: "BRF7", title: "BR-1.27"), build_result ],
      contract: build_contract,
      candles: build_candles,
      calls: calls
    ) do
      get futures_path, params: { date: "2026-12-11", instrument: "DOGE" }
    end

    assert_response :success
    assert_equal "BRF7", calls.last[:secid]
  end

  test "shows closed trading status and the next session" do
    with_services(
      results: [ build_result ],
      contract: build_contract,
      candles: build_candles,
      schedule: build_schedule(open: false)
    ) do
      get futures_path, params: { date: "2026-12-11" }
    end

    assert_response :success
    assert_select "span", text: /Торги закрыты/
    assert_select "p", text: /Следующая сессия: 14.12 в 07:00/
  end

  test "shows the top 100 contracts by turnover" do
    results = Array.new(101) { |index| build_result(secid: "S#{index}", title: "T#{index}") }

    with_services(results: results, contract: build_contract, candles: build_candles) do
      get futures_path, params: { date: "2026-12-11" }
    end

    assert_response :success
    assert_select "tbody tr", count: 100
    assert_select "span", text: /Показаны 100 из 101/
  end

  test "renders an empty state when there are no futures trades" do
    with_services(results: [], contract: nil, candles: []) do
      get futures_path, params: { date: "2026-12-12" }
    end

    assert_response :success
    assert_select "p", text: /За эту дату данных нет/
  end

  private

  def with_services(results:, contract:, candles:, calls: [], schedule: build_schedule)
    with_stubbed_new(Moex::FutureResults, service_with(results)) do
      with_stubbed_new(Moex::FutureContract, contract_service(contract)) do
        with_stubbed_new(Moex::FutureCandles, candles_service(candles, calls: calls)) do
          with_stubbed_new(Moex::TradingSchedule, schedule_service(schedule)) do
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

  def contract_service(contract)
    Object.new.tap do |service|
      service.define_singleton_method(:call) { |secid:| contract }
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

  def schedule_service(status)
    Object.new.tap do |service|
      service.define_singleton_method(:call) { |board: nil| status }
    end
  end

  def build_result(secid: "SRZ6", title: "SBRF-12.26", turnover: 123_456_789.5)
    Moex::FutureResults::Result.new(
      secid: secid,
      title: title,
      asset_code: "SBRF",
      trade_date: Date.new(2026, 12, 11),
      open: 27_700.0,
      low: 27_650.0,
      high: 27_850.0,
      close: 27_780.0,
      settle_price: 27_787.0,
      waprice: 27_760.0,
      change_percent: 0.29,
      turnover: turnover,
      volume: 4_000,
      open_position: 426_000,
      num_trades: 1_500
    )
  end

  def build_contract
    Moex::FutureContract::Contract.new(
      secid: "SRZ6",
      boardid: "RFUD",
      shortname: "SBRF-12.26",
      secname: "Фьючерсный контракт SBRF-12.26",
      asset_code: "SBRF",
      last_trade_date: Date.new(2026, 12, 17),
      decimals: 0,
      lot_volume: 100,
      min_step: 1.0,
      step_price: 1.0,
      initial_margin: 4_746.51,
      prev_settle_price: 27_787,
      last_settle_price: 27_787,
      bid: 27_730,
      offer: 27_750,
      last: 27_750,
      open_position: 426_480,
      turnover: 111_511_746,
      volume: 4_009,
      num_trades: 1_446
    )
  end

  def build_candles
    [
      Moex::FutureCandles::Candle.new(
        date: Date.new(2026, 12, 10),
        open: 27_600.0,
        high: 27_750.0,
        low: 27_500.0,
        close: 27_700.0,
        turnover: 0,
        volume: 3_500
      ),
      Moex::FutureCandles::Candle.new(
        date: Date.new(2026, 12, 11),
        open: 27_700.0,
        high: 27_850.0,
        low: 27_650.0,
        close: 27_780.0,
        turnover: 0,
        volume: 4_000
      )
    ]
  end

  def build_schedule(open: true)
    weekend = Moex::TradingSchedule::Session.new(
      trade_date: Date.new(2026, 12, 14),
      boardid: "-",
      secid: "-",
      type: "weekend_session",
      title: "Дополнительная сессия выходного дня",
      time_from: moscow_time("2026-12-13 10:00"),
      time_till: moscow_time("2026-12-13 19:00")
    )
    morning = Moex::TradingSchedule::Session.new(
      trade_date: Date.new(2026, 12, 14),
      boardid: "-",
      secid: "-",
      type: "morning_session",
      title: "Утренняя сессия",
      time_from: moscow_time("2026-12-14 07:00"),
      time_till: moscow_time("2026-12-14 09:00")
    )

    Moex::TradingSchedule::Status.new(
      available: true,
      open: open,
      current: open ? weekend : nil,
      next_session: morning,
      sessions: open ? [ weekend, morning ] : [ morning ],
      now: open ? moscow_time("2026-12-13 14:42") : moscow_time("2026-12-13 20:00")
    )
  end

  def moscow_time(value)
    Time.find_zone!("Europe/Moscow").parse(value)
  end
end
