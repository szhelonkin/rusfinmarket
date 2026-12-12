require "test_helper"

class Moex::OptionPricerTest < ActiveSupport::TestCase
  test "prices an at-the-money call with Black-76" do
    price = pricer(rate: 0.0).call(type: :call, strike: 100.0)

    assert_in_delta 7.9656, price.fair_price, 0.001
    assert_in_delta 0.0, price.intrinsic_value, 0.001
    assert_in_delta 7.9656, price.time_value, 0.001
    assert_equal 100.0, price.forward_price
    assert_in_delta 1.0, price.time_to_expiry, 0.0001
  end

  test "prices an at-the-money put with Black-76" do
    price = pricer(rate: 0.0).call(type: :put, strike: 100.0)

    assert_in_delta 7.9656, price.fair_price, 0.001
  end

  test "returns intrinsic value at expiration" do
    call_price = pricer(expiration_date: today).call(type: :call, strike: 90.0)
    put_price = pricer(expiration_date: today).call(type: :put, strike: 90.0)

    assert_in_delta 10.0, call_price.fair_price, 0.001
    assert_in_delta 10.0, call_price.intrinsic_value, 0.001
    assert_equal 0.0, call_price.time_value
    assert_equal 0.0, put_price.fair_price
  end

  test "grows the forward price for a spot underlying" do
    price = pricer(underlying_type: "S", rate: 0.16).call(type: :call, strike: 117.351)

    assert_in_delta 117.351, price.forward_price, 0.001
    assert_in_delta 7.9656, price.fair_price, 0.001
  end

  test "computes annualized historical volatility from close prices" do
    volatility = Moex::OptionPricer.historical_volatility(candles(100, 110, 100))

    assert_in_delta 2.1397, volatility, 0.001
  end

  test "returns no volatility with too few candles" do
    assert_nil Moex::OptionPricer.historical_volatility(candles(100, 110))
  end

  private

  def today
    Date.new(2026, 1, 1)
  end

  def pricer(expiration_date: Date.new(2027, 1, 1), underlying_type: "F", rate: Moex::OptionPricer::RISK_FREE_RATE)
    Moex::OptionPricer.new(
      underlying_price: 100.0,
      expiration_date: expiration_date,
      today: today,
      volatility: 0.2,
      underlying_type: underlying_type,
      rate: rate
    )
  end

  def candles(*closes)
    closes.each_with_index.map do |close, index|
      Moex::UnderlyingCandles::Candle.new(
        date: today + index,
        open: close,
        high: close,
        low: close,
        close: close,
        turnover: 0,
        volume: 1
      )
    end
  end
end
