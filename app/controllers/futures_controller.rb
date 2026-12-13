class FuturesController < ApplicationController
  LOOKBACK_DAYS = 10
  CHART_PERIODS = { "30" => 30, "90" => 90, "180" => 180 }.freeze
  DEFAULT_CHART_PERIOD = "90"
  RESULT_LIMIT = 100

  def index
    @today = moscow_today
    @date = selected_date
    @results = []
    @total_results = 0
    @instruments = []
    @instrument = nil
    @selected_result = nil
    @contract = nil
    @candles = []
    @chart_periods = CHART_PERIODS
    @chart_period = selected_chart_period
    @chart_error = nil
    @schedule = nil
    @error = nil

    @results = Moex::FutureResults.new.call(date: @date)

    if @results.empty? && params[:date].blank?
      @date, @results = latest_available_date(before: @date)
    end

    @total_results = @results.size
    @results = @results.first(RESULT_LIMIT)
    assign_instrument
    @contract = load_contract
    build_chart
    @schedule = Moex::TradingSchedule.new.call(board: Moex::FutureResults::BOARD_ID)
  rescue Moex::Client::Error => e
    @results = []
    @total_results = 0
    @instruments = []
    @selected_result = nil
    @schedule = nil
    @error = e.message
  end

  private

  def selected_date
    date = params[:date].present? ? Date.iso8601(params[:date]) : default_date
    [ date, moscow_today ].min
  rescue Date::Error
    default_date
  end

  def default_date
    date = moscow_today
    date -= 1 while date.saturday? || date.sunday?
    date
  end

  def selected_chart_period
    CHART_PERIODS.key?(params[:period]) ? params[:period] : DEFAULT_CHART_PERIOD
  end

  def latest_available_date(before:)
    date = before

    LOOKBACK_DAYS.times do
      date -= 1
      next if date.saturday? || date.sunday?

      results = Moex::FutureResults.new.call(date: date)
      return [ date, results ] if results.any?
    end

    [ before, [] ]
  end

  def assign_instrument
    @instruments = @results
    requested = params[:instrument].presence
    @instrument = @instruments.find { |result| result.secid == requested }&.secid
    @instrument ||= @instruments.first&.secid
    @selected_result = @instruments.find { |result| result.secid == @instrument }
  end

  def load_contract
    return if @instrument.nil?

    Moex::FutureContract.new.call(secid: @instrument)
  rescue Moex::Client::Error
    nil
  end

  def build_chart
    return if @instrument.nil?

    from = @date - CHART_PERIODS.fetch(@chart_period) + 1
    @candles = Moex::FutureCandles.new.call(
      secid: @instrument,
      from: from,
      till: @date
    )
  rescue Moex::Client::Error => e
    @candles = []
    @chart_error = e.message
  end

  def moscow_today
    Time.find_zone!("Europe/Moscow").today
  end
end
