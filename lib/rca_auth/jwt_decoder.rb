# frozen_string_literal: true

class RcaAuth::JwtDecoder < RcaAuth::Service
  def self.call(exp_leeway: 0, token:)
    new(exp_leeway:, token:).call
  end

  def call
    decoded_token = JWT.decode(
      token,
      RcaAuth.jwt_secret,
      true,
      { algorithm: RcaAuth.jwt_signing_algorithm, exp_leeway: }
    )

    decoded_token.reduce({}) { |map, data| map.merge(data) }.with_indifferent_access
  end

  private

  attr_accessor :exp_leeway, :token

  def initialize(exp_leeway:, token:)
    super()
    self.exp_leeway = exp_leeway
    self.token = token
  end
end
