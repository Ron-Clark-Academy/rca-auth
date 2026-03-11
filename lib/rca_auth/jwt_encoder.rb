# frozen_string_literal: true

class RcaAuth::JwtEncoder < RcaAuth::Service
  def self.call(payload: {})
    new(payload:).call
  end

  def call
    JWT.encode(payload, RcaAuth.jwt_secret, RcaAuth.jwt_signing_algorithm)
  end

  private

  attr_accessor :payload

  def initialize(payload:)
    super()
    self.payload = payload
  end
end
