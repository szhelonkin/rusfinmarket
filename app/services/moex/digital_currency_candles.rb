module Moex
  # Daily OHLCV candles for an instrument of the digital currency market.
  class DigitalCurrencyCandles
    CANDLES_PATH = "/iss/engines/stock/markets/digital/securities/%s/candles.json".freeze
    INTERVAL = 24

    Candle = Data.define(:date, :open, :high, :low, :close, :turnover, :volume)

    include Table

    def initialize(client: Client.new)
      @client = client
    end

    def call(secid:, from:, till:)
      payload = @client.get_json(
        format(CANDLES_PATH, URI.encode_www_form_component(secid)),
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
