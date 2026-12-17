# frozen_string_literal: true

class RcaAuth::RefreshGraceReplayer < RcaAuth::Service
  def self.call(idempotency_key:, presented_refresh_token:)
    new(idempotency_key:, presented_refresh_token:).call
  end

  def call
    return nil if raw.nil?

    {
      access_token: RcaAuth::JwtEncoder.call(payload: record["access_payload"]),
      refresh_token: RcaAuth::JwtEncoder.call(payload: record["refresh_payload"]),
    }
  end

  private

  attr_accessor :idempotency_key, :presented_refresh_token

  def raw
    @raw ||= RcaAuth.redis.get(
      RcaAuth.refresh_grace_key_for(idempotency_key, presented_refresh_token)
    )
  end

  def record
    @record ||= JSON.parse(raw)
  end

  def initialize(idempotency_key:, presented_refresh_token:)
    super()
    self.idempotency_key = idempotency_key
    self.presented_refresh_token = presented_refresh_token
  end
end
