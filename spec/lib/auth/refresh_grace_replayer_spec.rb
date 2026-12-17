# frozen_string_literal: true

RSpec.describe RcaAuth::RefreshGraceReplayer do
  let(:idempotency_key) { "idem-#{rand(10_000)}" }
  let(:presented_refresh_token) { tokens[:refresh_token] }
  let(:replay_tokens) do
    RcaAuth::RefreshGraceReplayer.call(idempotency_key:, presented_refresh_token:)
  end
  let(:tokens) { RcaAuth::Authorizer.call(user_info:) }
  let(:user_info) { { id: rand(1000), name: "John Doe" } }

  before do
    RcaAuth::RefreshGraceWriter.call(
      consumed_refresh_token: tokens[:refresh_token],
      idempotency_key:,
      tokens:
    )
  end

  def decode(token)
    JWT.decode(token, RcaAuth.jwt_secret, true, algorithm: RcaAuth.jwt_signing_algorithm).first
  end

  it "Replays the originally issued token pair" do
    expect(replay_tokens).to eq(tokens)
  end

  it "Re-signs tokens that decode to the original claims and expiry" do
    expect(decode(replay_tokens[:access_token])).to eq(decode(tokens[:access_token]))
    expect(decode(replay_tokens[:refresh_token])).to eq(decode(tokens[:refresh_token]))
  end

  context "When no grace record exists" do
    before { RcaAuth.redis.flushdb }

    it "Returns nil" do
      expect(replay_tokens).to be_nil
    end
  end

  context "When the presented refresh token does not match the stored fingerprint" do
    let(:presented_refresh_token) { "a-different-refresh-token" }

    it "Returns nil" do
      expect(replay_tokens).to be_nil
    end
  end
end
