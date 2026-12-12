module Moex
  # One row of daily trading results shared by the dashboard markets.
  TradingResult = Data.define(
    :secid, :title, :boardid, :boardname, :currency,
    :open, :low, :high, :close, :legal_close, :waprice, :last,
    :bid, :offer, :turnover, :volume
  ) do
    def rub? = currency == "SUR"

    def traded? = [ open, low, high, close, waprice, last ].compact.any?
  end
end
