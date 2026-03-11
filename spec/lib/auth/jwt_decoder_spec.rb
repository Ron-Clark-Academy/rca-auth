# frozen_string_literal: true

RSpec.describe RcaAuth::JwtDecoder do
  let(:decoded_token) { RcaAuth::JwtDecoder.call(token:) }
  let(:payload) { { action: "authentication", dat: { id: rand(1..999) }, exp: rand(1..10).hours.from_now.to_i } }
  let(:token) { RcaAuth::JwtEncoder.call(payload:) }

  before { Timecop.freeze }

  after { Timecop.return }

  it "Decodes a JWT and returns the payload as a HashWithIndifferentAccess" do
    expect(decoded_token).to be_a(HashWithIndifferentAccess)
    expect(decoded_token).to include(payload.with_indifferent_access)
  end

  context "When the token has expired" do
    let(:payload) { { action: "authentication", dat: { id: 1 }, exp: 1.second.ago.to_i } }

    it "Raises an expired signature error" do
      expect { decoded_token }.to raise_error(JWT::ExpiredSignature)
    end

    context "And exp_leeway is provided" do
      let(:decoded_token) { RcaAuth::JwtDecoder.call(exp_leeway: 10, token:) }

      it "Allows decoding within the leeway window" do
        expect(decoded_token).to include(payload.with_indifferent_access)
      end
    end
  end
end
