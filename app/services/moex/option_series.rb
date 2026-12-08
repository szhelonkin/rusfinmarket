module Moex
  # Traded option series for a base asset on the MOEX derivatives market.
  class OptionSeries
    PATH = "/iss/statistics/engines/futures/markets/options/series.json".freeze

    include Table

    Series = Data.define(
      :name, :asset_code, :underlying_asset, :expiration_date, :series_type,
      :exec_type, :margin_style, :central_strike, :strike_from, :strike_till,
      :on_spot
    ) do
      def on_spot? = on_spot
    end

    def initialize(client: Client.new)
      @client = client
    end

    def call(asset: nil)
      params = { "iss.meta": "off" }
      params[:asset_code] = asset if asset.present?

      payload = @client.get_json(PATH, params)

      table(payload, "series")
        .select { |row| row["is_traded"].to_i == 1 }
        .map { |row| build_series(row) }
        .sort_by { |series| [ series.expiration_date, series.name ] }
    end

    private

    def build_series(row)
      Series.new(
        name: row["name"],
        asset_code: row["asset_code"],
        underlying_asset: row["underlying_asset"],
        expiration_date: Date.iso8601(row["expiration_date"]),
        series_type: row["series_type"],
        exec_type: row["exec_type"],
        margin_style: row["margin_style"],
        central_strike: row["central_strike"],
        strike_from: row["strike_from"],
        strike_till: row["strike_till"],
        on_spot: row["option_on_spot"].to_i == 1
      )
    end
  end
end
