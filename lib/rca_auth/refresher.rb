# frozen_string_literal: true

class RcaAuth::Refresher < RcaAuth::Service
  def self.call(access_token:, idempotency_key: nil, refresh_token:, user_info:)
    new(access_token:, idempotency_key:, refresh_token:, user_info:).call
  end

  def call
    confirm_access_token
    confirm_refresh_token
    tokens = RcaAuth::Authorizer.call(user_info:)
    write_grace_record(tokens)
    tokens
  rescue RcaAuth::TokenAlreadyUsedError => e
    replayed = replay_tokens
    raise e if replayed.nil?

    replayed
  end

  private

  attr_accessor :access_token, :idempotency_key, :refresh_token, :user_info

  def confirm_access_token
    RcaAuth::TokenConfirmer.call(
      action: RcaAuth::TOKEN_ACTION_AUTHENTICATION,
      skip_expiration_check: true,
      token: access_token,
    )
  end

  def confirm_refresh_token
    RcaAuth::TokenConfirmer.call(
      action: RcaAuth::TOKEN_ACTION_AUTHENTICATION_REFRESH,
      token: refresh_token,
    )
  end

  def grace_active?
    idempotency_key.present? && RcaAuth.hmac_signing? && RcaAuth.refresh_grace_enabled?
  end

  def replay_tokens
    return nil unless grace_active?

    RcaAuth::RefreshGraceReplayer.call(
      idempotency_key:,
      presented_refresh_token: refresh_token,
    )
  rescue StandardError => e
    RcaAuth.logger.warn("rca_auth: refresh grace replay failed: #{e.class}: #{e.message}")
    nil
  end

  # Best-effort: a successful rotate must still return its minted pair even if
  # recording the grace record fails, otherwise a Redis blip would strand the
  # user on a consumed token.
  def write_grace_record(tokens)
    return unless grace_active?

    RcaAuth::RefreshGraceWriter.call(
      consumed_refresh_token: refresh_token,
      idempotency_key:,
      tokens:,
    )
  rescue StandardError => e
    RcaAuth.logger.warn("rca_auth: refresh grace record write failed: #{e.class}: #{e.message}")
    nil
  end

  def initialize(access_token:, idempotency_key:, refresh_token:, user_info:)
    super()
    self.access_token = access_token
    self.idempotency_key = idempotency_key
    self.refresh_token = refresh_token
    self.user_info = user_info
  end
end
