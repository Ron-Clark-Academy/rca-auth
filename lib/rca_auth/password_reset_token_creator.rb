# frozen_string_literal: true

class RcaAuth::PasswordResetTokenCreator < RcaAuth::Service
  def self.call(user_id:)
    RcaAuth::SecurityTokenCreator.call(
      action: RcaAuth::TOKEN_ACTION_PASSWORD_RESET,
      claims: { user_id: },
      expires_at: RcaAuth.password_reset_expiration
    )
  end
end
