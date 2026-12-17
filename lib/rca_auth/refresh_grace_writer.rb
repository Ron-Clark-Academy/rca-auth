# frozen_string_literal: true

class RcaAuth::RefreshGraceWriter < RcaAuth::Service
  def self.call(consumed_refresh_token:, idempotency_key:, tokens:)
    new(consumed_refresh_token:, idempotency_key:, tokens:).call
  end

  def call
    RcaAuth.redis.set(
      RcaAuth.refresh_grace_key_for(idempotency_key),
      record.to_json,
      ex: RcaAuth.refresh_grace_ttl
    )
  end

  private

  attr_accessor :consumed_refresh_token, :idempotency_key, :tokens

  def decode(token)
    JWT.decode(
      token,
      RcaAuth.jwt_secret,
      true,
      algorithm: RcaAuth.jwt_signing_algorithm
    ).first
  end

  def record
    {
      "access_payload" => decode(tokens[:access_token]),
      "consumed_refresh_fp" => RcaAuth.token_fingerprint(consumed_refresh_token),
      "refresh_payload" => decode(tokens[:refresh_token]),
    }
  end

  def initialize(consumed_refresh_token:, idempotency_key:, tokens:)
    super()
    self.consumed_refresh_token = consumed_refresh_token
    self.idempotency_key = idempotency_key
    self.tokens = tokens
  end
end
