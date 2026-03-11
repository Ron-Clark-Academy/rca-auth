# frozen_string_literal: true

class RcaAuth::Authorizer < RcaAuth::Service
  def self.call(user_info: {})
    new(user_info:).call
  end

  def call
    { access_token:, refresh_token: }
  end

  private

  attr_accessor :user_info

  def access_token
    RcaAuth::SecurityTokenCreator.call(
      action: RcaAuth::TOKEN_ACTION_AUTHENTICATION,
      claims: user_info,
      expires_at: RcaAuth.access_token_expiration
    )
  end

  def refresh_token
    RcaAuth::SecurityTokenCreator.call(
      action: RcaAuth::TOKEN_ACTION_AUTHENTICATION_REFRESH,
      claims: user_info,
      expires_at: RcaAuth.refresh_token_expiration
    )
  end

  def initialize(user_info:)
    super()
    self.user_info = user_info
  end
end
