# frozen_string_literal: true

RSpec.describe RcaAuth::RefreshGraceWriter do
  let(:consumed_refresh_token) { tokens[:refresh_token] }
  let(:idempotency_key) { "idem-#{rand(10_000)}" }
  let(:key) { RcaAuth.refresh_grace_key_for(idempotency_key) }
  let(:stored_record) { JSON.parse(RcaAuth.redis.get(key)) }
  let(:tokens) { RcaAuth::Authorizer.call(user_info:) }
  let(:user_info) { { id: rand(1000), name: "John Doe" } }
  let(:write_grace_record) do
    RcaAuth::RefreshGraceWriter.call(consumed_refresh_token:, idempotency_key:, tokens:)
  end

  def decode(token)
    JWT.decode(token, RcaAuth.jwt_secret, true, algorithm: RcaAuth.jwt_signing_algorithm).first
  end

  it "Stores the refresh fingerprint and both token payloads at the grace key" do
    write_grace_record

    expect(stored_record).to eq(
      "access_payload" => decode(tokens[:access_token]),
      "consumed_refresh_fp" => RcaAuth.token_fingerprint(consumed_refresh_token),
      "refresh_payload" => decode(tokens[:refresh_token])
    )
  end

  it "Expires the record after the grace TTL" do
    write_grace_record

    expect(RcaAuth.redis.ttl(key)).to be_within(2).of(RcaAuth.refresh_grace_ttl)
  end
end
