module Moex
  # Underlying assets that have option series listed on the MOEX derivatives market.
  class OptionAssets
    PATH = "/iss/statistics/engines/futures/markets/options/assets.json".freeze
    LIMIT = 10_000

    include Table

    Asset = Data.define(:code, :title, :trade_date)

    def initialize(client: Client.new)
      @client = client
    end

    def call
      rows = table(payload, "asset_volumes")

      rows
        .select { |row| row["asset"].present? }
        .group_by { |row| row["asset"] }
        .map { |code, group| build_asset(code, group.first) }
        .sort_by(&:title)
    end

    private

    def payload
      @client.get_json(PATH, limit: LIMIT, "iss.meta": "off")
    end

    def build_asset(code, row)
      Asset.new(
        code: code,
        title: row["shortname"].presence || code,
        trade_date: row["tradedate"].present? ? Date.iso8601(row["tradedate"]) : nil
      )
    end
  end
end
