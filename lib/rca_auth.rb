# frozen_string_literal: true

require "active_support"
require 'active_support/core_ext'
require 'active_support/core_ext/enumerable'
require "active_support/core_ext/hash/indifferent_access"
require "active_support/core_ext/numeric/time"
require "digest"
require 'jwt'
require "logger"
require "bundler/setup"

module RcaAuth
  class ConfigurationError < StandardError; end
  class InvalidTokenActionError < StandardError; end
  class NoJwtExpirationError < StandardError; end
  class TokenAlreadyUsedError < StandardError; end
  DEFAULT_REFRESH_GRACE_TTL_SECONDS = 4 * 60 * 60
  TOKEN_ACTION_AUTHENTICATION = "authentication"
  TOKEN_ACTION_AUTHENTICATION_REFRESH = "authentication_refresh"
  TOKEN_ACTION_PASSWORD_RESET = "password_reset"
  TOKEN_ACTION_PASSWORDLESS_LOGIN = "passwordless_login"

  class << self
    attr_accessor :access_token_ttl_minutes,
      :jwt_secret,
      :jwt_signing_algorithm,
      :password_reset_ttl_days,
      :passwordless_login_ttl_minutes,
      :redis,
      :refresh_grace_enabled,
      :refresh_grace_ttl_seconds,
      :refresh_token_ttl_days
    attr_writer :logger
  end

  def self.logger
    @logger ||= Logger.new(File::NULL)
  end

  def self.access_token_expiration
    access_token_ttl_minutes.minutes.from_now
  end

  def self.blacklist_key_for_token(token)
    "TOKEN_BLACKLIST-#{token}"
  end

  # Refresh grace only replays when re-signing a stored payload reproduces the
  # exact token string, so rotation can still revoke it. HMAC signatures are
  # deterministic; ECDSA/RSA-PSS are not, so grace stays off for them.
  def self.hmac_signing?
    jwt_signing_algorithm.to_s.start_with?("HS")
  end

  def self.password_reset_expiration
    password_reset_ttl_days.days.from_now
  end

  def self.passwordless_login_expiration
    passwordless_login_ttl_minutes.minutes.from_now
  end

  def self.refresh_grace_enabled?
    override = redis.get("rca_auth:refresh_grace_enabled")
    return true if override == "1"
    return false if override == "0"

    !!refresh_grace_enabled
  end

  def self.refresh_grace_key_for(idempotency_key, refresh_token)
    "REFRESH_GRACE-#{idempotency_key}-#{token_fingerprint(refresh_token)}"
  end

  def self.refresh_grace_ttl
    refresh_grace_ttl_seconds || DEFAULT_REFRESH_GRACE_TTL_SECONDS
  end

  def self.refresh_token_expiration
    refresh_token_ttl_days.days.from_now
  end

  def self.token_fingerprint(token)
    Digest::SHA256.hexdigest(token)
  end

  REQUIRED_CONFIGURATION = [
    :access_token_ttl_minutes,
    :jwt_secret,
    :jwt_signing_algorithm,
    :password_reset_ttl_days,
    :passwordless_login_ttl_minutes,
    :redis,
    :refresh_token_ttl_days,
  ].freeze

  def self.validate_configuration!
    missing = REQUIRED_CONFIGURATION.select { |field| public_send(field).nil? }
    return if missing.empty?

    raise ConfigurationError, "RcaAuth is missing required configuration: #{missing.join(', ')}"
  end
end

require_relative "./rca_auth/service"
Dir["#{File.dirname(__FILE__)}/**/*.rb"].sort.each { |f| require f }
