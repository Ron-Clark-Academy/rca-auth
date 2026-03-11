# frozen_string_literal: true

RSpec.describe RcaAuth::JwtEncoder do
  let(:encoded_token) { RcaAuth::JwtEncoder.call(payload:) }
  let(:payload) { { action: "authentication", dat: { id: 1 }, exp: 1.hour.from_now.to_i } }

  before { Timecop.freeze }

  after { Timecop.return }

  it "Encodes a payload into a JWT that can be decoded" do
    decoded = RcaAuth::JwtDecoder.call(token: encoded_token)

    expect(decoded).to include(payload.with_indifferent_access)
  end

  it "Signs the token with the configured algorithm" do
    header = JWT.decode(encoded_token, nil, false).last

    expect(header["alg"]).to eq(RcaAuth.jwt_signing_algorithm)
  end

  context "When the token is decoded with a different secret" do
    it "Raises a verification error" do
      expect {
        JWT.decode(encoded_token, "wrong_secret", true, { algorithm: RcaAuth.jwt_signing_algorithm })
      }.to raise_error(JWT::VerificationError)
    end
  end
end
