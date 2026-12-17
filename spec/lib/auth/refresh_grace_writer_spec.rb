# frozen_string_literal: true

RSpec.describe RcaAuth::RefreshGraceWriter do
  let(:consumed_refresh_token) { tokens[:refresh_token] }
  let(:idempotency_key) { "idem-#{rand(10_000)}" }
  let(:key) { RcaAuth.refresh_grace_key_for(idempotency_key, consumed_refresh_token) }
  let(:stored_record) { JSON.parse(RcaAuth.redis.get(key)) }
  let(:tokens) { RcaAuth::Authorizer.call(user_info:) }
  let(:user_info) { { id: rand(1000), name: "John Doe" } }
  let(:write_grace_record) do
    RcaAuth::RefreshGraceWriter.call(consumed_refresh_token:, idempotency_key:, tokens:)
  end

  def decode(token)
    JWT.decode(token, RcaAuth.jwt_secret, true, algorithm: RcaAuth.jwt_signing_algorithm).first
  end

  it "Stores both issued token payloads at the fingerprint-scoped grace key" do
    write_grace_record

    expect(stored_record).to eq(
      "access_payload" => decode(tokens[:access_token]),
      "refresh_payload" => decode(tokens[:refresh_token])
    )
  end

  it "Expires the record after the grace TTL" do
    write_grace_record

    expect(RcaAuth.redis.ttl(key)).to be_within(2).of(RcaAuth.refresh_grace_ttl)
  end

  it "Keeps the first pair recorded for a key and does not overwrite it" do
    write_grace_record
    first_record = RcaAuth.redis.get(key)

    RcaAuth::RefreshGraceWriter.call(
      consumed_refresh_token:,
      idempotency_key:,
      tokens: RcaAuth::Authorizer.call(user_info: { id: 999, name: "Jane Doe" })
    )

    expect(RcaAuth.redis.get(key)).to eq(first_record)
  end
end
