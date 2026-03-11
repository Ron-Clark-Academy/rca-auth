# frozen_string_literal: true

class RcaAuth::JwtTokenTtlCalculator < RcaAuth::Service
  def self.call(token:)
    payload = RcaAuth::JwtDecoder.call(token:)
    raise RcaAuth::NoJwtExpirationError unless payload.key?(:exp)

    payload[:exp] - Time.now.to_i
  rescue JWT::ExpiredSignature
    0
  end
end
