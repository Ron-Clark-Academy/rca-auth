# frozen_string_literal: true

class RcaAuth::PasswordlessLoginTokenCreator < RcaAuth::Service
  def self.call(user_id:)
    RcaAuth::SecurityTokenCreator.call(
      action: RcaAuth::TOKEN_ACTION_PASSWORDLESS_LOGIN,
      claims: { user_id: },
      expires_at: RcaAuth.passwordless_login_expiration
    )
  end
end
