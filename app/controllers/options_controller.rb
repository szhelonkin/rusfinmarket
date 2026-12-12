class OptionsController < ApplicationController
  DEFAULT_ASSET = "SBRF"
  CHART_PERIODS = { "30" => 30, "90" => 90, "180" => 180 }.freeze
  DEFAULT_CHART_PERIOD = "90"

  def index
    @error = nil
    @assets = []
    @series = []
    @selected_series = nil
    @board = nil
    @volume = nil
    @chart_periods = CHART_PERIODS
    @chart_period = selected_chart_period
    @underlying_candles = []
    @underlying_chart_error = nil
    @fair_values = {}
    @model_volatility = nil
    @model_rate = Moex::OptionPricer::RISK_FREE_RATE
    @underlying_type = nil

    all_series = Moex::OptionSeries.new.call
    @assets = build_assets(all_series)
    @asset = selected_asset
    return if @asset.nil?

    @series = all_series.select { |series| series.asset_code == @asset }
    @selected_series = selected_series
    return if @selected_series.nil?

    @board = Moex::OptionBoard.new.call(
      asset: @selected_series.underlying_asset,
      expiration_date: @selected_series.expiration_date
    )
    @volume = series_volume
    build_underlying_chart
    build_fair_values
  rescue Moex::Client::Error => e
    @error = e.message
  end

  private

  def selected_chart_period
    CHART_PERIODS.key?(params[:period]) ? params[:period] : DEFAULT_CHART_PERIOD
  end

  def build_underlying_chart
    underlying = @board.reference
    secid = underlying&.underlying_asset.presence || @selected_series.underlying_asset

    @underlying_candles = Moex::UnderlyingCandles.new.call(
      secid: secid,
      underlying_type: underlying_type,
      from: moscow_today - CHART_PERIODS.fetch(@chart_period) + 1,
      till: moscow_today
    )
  rescue Moex::Client::Error => e
    @underlying_candles = []
    @underlying_chart_error = e.message
  end

  def build_fair_values
    @underlying_type = underlying_type
    @model_volatility = model_volatility
    price = underlying_price
    return if @model_volatility.nil? || price.nil?

    pricer = Moex::OptionPricer.new(
      underlying_price: price,
      expiration_date: @selected_series.expiration_date,
      today: moscow_today,
      volatility: @model_volatility,
      underlying_type: underlying_type
    )

    @board.call_quotes.each do |quote|
      @fair_values[quote.secid] = pricer.call(type: :call, strike: quote.strike)
    end
    @board.put_quotes.each do |quote|
      @fair_values[quote.secid] = pricer.call(type: :put, strike: quote.strike)
    end
  end

  def model_volatility
    historical = Moex::OptionPricer.historical_volatility(@underlying_candles)
    return historical if historical&.positive?

    implied = (@board.call_quotes + @board.put_quotes).filter_map(&:volatility).select(&:positive?)
    return if implied.empty?

    implied.sort[implied.size / 2] / 100.0
  end

  def underlying_price
    candle_price = @underlying_candles.last&.close.to_f
    return candle_price if candle_price.positive?

    @board.reference&.underlying_price
  end

  def underlying_type
    @board.reference&.underlying_type.presence || (@selected_series.on_spot? ? "S" : "F")
  end

  def moscow_today
    Time.find_zone!("Europe/Moscow").today
  end

  def build_assets(series)
    codes = series.map(&:asset_code).uniq
    known = Moex::OptionAssets.new.call.index_by(&:code)

    codes
      .map { |code| known[code] || fallback_asset(code) }
      .sort_by(&:code)
  rescue Moex::Client::Error
    codes.sort.map { |code| fallback_asset(code) }
  end

  def fallback_asset(code)
    Moex::OptionAssets::Asset.new(code: code, title: code, trade_date: nil)
  end

  def selected_asset
    codes = @assets.map(&:code)
    return if codes.empty?

    requested = params[:asset].presence
    return requested if codes.include?(requested)

    codes.include?(DEFAULT_ASSET) ? DEFAULT_ASSET : codes.first
  end

  def selected_series
    return if @series.empty?

    requested = params[:series].presence
    @series.find { |series| series.name == requested } || @series.first
  end

  def series_volume
    Moex::OptionVolumes.new.call(asset: @selected_series.underlying_asset)
      .find { |volume| volume.expiration_date == @selected_series.expiration_date }
  rescue Moex::Client::Error
    nil
  end
end
