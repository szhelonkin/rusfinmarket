class TradingResultsController < ApplicationController
  MARKET_LAUNCH_DATE = Date.new(2026, 12, 1)
  LOOKBACK_DAYS = 10

  CHART_INSTRUMENTS = Moex::DigitalCurrencyResults::TITLES.freeze
  CHART_PERIODS = { "7" => 7, "30" => 30, "90" => 90 }.freeze
  DEFAULT_CHART_INSTRUMENT = "BTCRUB_TOM"
  DEFAULT_CHART_PERIOD = "30"

  def index
    @today = moscow_today
    @date = selected_date
    @results = []
    @candles = []
    @chart_error = nil

    assign_chart_filters
    @results = fetch_results(@date)

    if @results.empty? && params[:date].blank?
      @date, @results = latest_available_date(before: @date)
    end

    build_chart
    @error = nil
  rescue Moex::Client::Error => e
    @results = []
    @error = e.message
  end

  private

  def selected_date
    date = params[:date].present? ? Date.iso8601(params[:date]) : default_date
    [ [ date, moscow_today ].min, MARKET_LAUNCH_DATE ].max
  rescue Date::Error
    default_date
  end

  def default_date
    date = moscow_today
    date -= 1 while date.saturday? || date.sunday?
    [ date, MARKET_LAUNCH_DATE ].max
  end

  def latest_available_date(before:)
    date = before

    LOOKBACK_DAYS.times do
      date -= 1
      break if date < MARKET_LAUNCH_DATE

      next if date.saturday? || date.sunday?

      results = fetch_results(date)
      return [ date, results ] if results.any?
    end

    [ before, [] ]
  end

  def assign_chart_filters
    @chart_instruments = CHART_INSTRUMENTS
    @chart_periods = CHART_PERIODS
    @chart_instrument = params[:instrument].presence_in(CHART_INSTRUMENTS.keys) || DEFAULT_CHART_INSTRUMENT
    @chart_period = CHART_PERIODS.key?(params[:period]) ? params[:period] : DEFAULT_CHART_PERIOD
    @chart_currency = @chart_instrument.include?("USD") ? "USD" : "SUR"
  end

  def build_chart
    from = [ @date - CHART_PERIODS.fetch(@chart_period) + 1, MARKET_LAUNCH_DATE ].max

    @candles = Moex::DigitalCurrencyCandles.new.call(
      secid: @chart_instrument,
      from: from,
      till: @date
    )
  rescue Moex::Client::Error => e
    @candles = []
    @chart_error = e.message
  end

  def fetch_results(date)
    Moex::DigitalCurrencyResults.new.call(date: date)
  end

  def moscow_today
    Time.find_zone!("Europe/Moscow").today
  end
end
