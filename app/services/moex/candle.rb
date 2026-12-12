module Moex
  # Daily OHLCV candle shared by the dashboard market services.
  Candle = Data.define(:date, :open, :high, :low, :close, :turnover, :volume)
end
