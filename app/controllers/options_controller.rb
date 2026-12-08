class OptionsController < ApplicationController
  DEFAULT_ASSET = "SBRF"

  def index
    @error = nil
    @assets = []
    @series = []
    @selected_series = nil
    @board = nil
    @volume = nil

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
  rescue Moex::Client::Error => e
    @error = e.message
  end

  private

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
