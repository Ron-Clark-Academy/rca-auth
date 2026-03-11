# frozen_string_literal: true

class RcaAuth::TokenBlacklistWriter < RcaAuth::Service
  def self.call(token:)
    new(token:).call
  end

  def call
    ttl = RcaAuth::JwtTokenTtlCalculator.call(token:)

    RcaAuth.redis.set(
      RcaAuth.blacklist_key_for_token(token), token, ex: ttl
    ) if ttl.positive?
  end

  private

  attr_accessor :token

  def initialize(token:)
    super()
    self.token = token
  end
end
