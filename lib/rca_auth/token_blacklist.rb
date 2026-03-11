# frozen_string_literal: true

class RcaAuth::TokenBlacklist < RcaAuth::Service
  def self.contains?(token:)
    !RcaAuth.redis.get(RcaAuth.blacklist_key_for_token(token)).nil?
  end
end
