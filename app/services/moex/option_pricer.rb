module Moex
  # Simple European option valuation for the option board.
  #
  # Futures options use Black-76 (the forward price is the underlying futures
  # price); spot options use Black-Scholes with a forward price grown at the
  # risk-free rate. The model ignores dividends and early exercise, so the
  # result is only an estimate.
  class OptionPricer
    RISK_FREE_RATE = 0.16
    TRADING_DAYS = 252
    DAYS_PER_YEAR = 365.0

    Price = Data.define(
      :fair_price, :intrinsic_value, :time_value, :forward_price,
      :time_to_expiry, :d1, :d2
    )

    # Annualized volatility of daily log returns. Returns nil when there are
    # not enough candles to estimate it.
    def self.historical_volatility(candles, window: 90)
      closes = candles.last(window + 1).filter_map { |candle| candle.close&.to_f }.select(&:positive?)
      return if closes.size < 3

      returns = closes.each_cons(2).map { |previous, current| Math.log(current / previous) }
      mean = returns.sum / returns.size
      variance = returns.sum { |value| (value - mean)**2 } / (returns.size - 1)

      Math.sqrt(variance * TRADING_DAYS)
    end

    def initialize(underlying_price:, expiration_date:, today:, volatility:, underlying_type:, rate: RISK_FREE_RATE)
      @underlying_price = underlying_price.to_f
      @time_to_expiry = [ (expiration_date - today).to_f / DAYS_PER_YEAR, 0.0 ].max
      @volatility = volatility.to_f
      @underlying_type = underlying_type
      @rate = rate.to_f
    end

    def call(type:, strike:)
      strike = strike.to_f
      intrinsic = intrinsic_value(type, strike)

      return intrinsic_price(intrinsic) if @time_to_expiry.zero? || @volatility.zero? ||
        @underlying_price <= 0 || strike <= 0

      forward = forward_price
      discount = Math.exp(-@rate * @time_to_expiry)
      sigma_sqrt_t = @volatility * Math.sqrt(@time_to_expiry)
      d1 = (Math.log(forward / strike) + 0.5 * sigma_sqrt_t**2) / sigma_sqrt_t
      d2 = d1 - sigma_sqrt_t
      fair_price =
        if type == :call
          discount * (forward * normal_cdf(d1) - strike * normal_cdf(d2))
        else
          discount * (strike * normal_cdf(-d2) - forward * normal_cdf(-d1))
        end

      Price.new(
        fair_price: fair_price,
        intrinsic_value: intrinsic,
        time_value: fair_price - intrinsic,
        forward_price: forward,
        time_to_expiry: @time_to_expiry,
        d1: d1,
        d2: d2
      )
    end

    private

    def intrinsic_value(type, strike)
      value = type == :call ? @underlying_price - strike : strike - @underlying_price
      [ value, 0.0 ].max
    end

    def intrinsic_price(intrinsic)
      Price.new(
        fair_price: intrinsic,
        intrinsic_value: intrinsic,
        time_value: 0.0,
        forward_price: forward_price,
        time_to_expiry: @time_to_expiry,
        d1: nil,
        d2: nil
      )
    end

    def forward_price
      return @underlying_price if @underlying_type == "F"

      @underlying_price * Math.exp(@rate * @time_to_expiry)
    end

    def normal_cdf(value)
      0.5 * (1.0 + Math.erf(value / Math.sqrt(2.0)))
    end
  end
end
