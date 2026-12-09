module Moex
  # Daily OHLCV candles for the asset underlying an option series.
  #
  # The ISS market depends on the underlying type reported by the option board:
  # futures (F) trade on FORTS, spot shares (S) on the stock market, and indexes
  # (I) on the index market.
  class UnderlyingCandles
    PATHS = {
      "F" => "/iss/engines/futures/markets/forts/securities/%s/candles.json",
      "S" => "/iss/engines/stock/markets/shares/securities/%s/candles.json",
      "I" => "/iss/engines/stock/markets/index/securities/%s/candles.json"
    }.freeze
    INTERVAL = 24

    Candle = Data.define(:date, :open, :high, :low, :close, :turnover, :volume)

    include Table

    def initialize(client: Client.new)
      @client = client
    end

    def call(secid:, underlying_type:, from:, till:)
      path = PATHS[underlying_type]
      return [] if path.nil?

      payload = @client.get_json(
        format(path, URI.encode_www_form_component(secid)),
        from: from.iso8601,
        till: till.iso8601,
        interval: INTERVAL,
        "iss.meta": "off"
      )

      table(payload, "candles")
        .map { |row| build_candle(row) }
        .sort_by(&:date)
    end

    private

    def build_candle(row)
      Candle.new(
        date: Date.parse(row.fetch("begin")),
        open: row["open"],
        high: row["high"],
        low: row["low"],
        close: row["close"],
        turnover: row["value"],
        volume: row["volume"]
      )
    end
  end
end
