module Moex
  # Daily volume and open interest for the option series of an underlying asset.
  class OptionVolumes
    PATH = "/iss/statistics/engines/futures/markets/options/assets/%s/volumes.json".freeze

    include Table

    Volume = Data.define(
      :expiration_date, :series_type, :turnover, :volume, :open_position,
      :open_position_change, :trade_date
    )

    def initialize(client: Client.new)
      @client = client
    end

    def call(asset:)
      payload = @client.get_json(
        format(PATH, URI.encode_www_form_component(asset)),
        "iss.meta": "off"
      )

      table(payload, "asset_volumes").map do |row|
        Volume.new(
          expiration_date: Date.iso8601(row["expiration_date"]),
          series_type: row["series_type"],
          turnover: row["valtoday"],
          volume: row["voltoday"],
          open_position: row["openposition"],
          open_position_change: row["oichange"],
          trade_date: row["tradedate"].present? ? Date.iso8601(row["tradedate"]) : nil
        )
      end
    end
  end
end
