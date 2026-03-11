RSpec.describe RcaAuth::TokenBlacklistWriter do
  let(:key) { RcaAuth.blacklist_key_for_token(token) }
  let(:token) { RcaAuth::Authorizer.call[:access_token] }
  let(:ttl) { 2 }

  before { RcaAuth.access_token_ttl_minutes = ttl }

  it "Adds given token to a blacklist redis for given duration" do
    expect { RcaAuth::TokenBlacklistWriter.call(token:) }
      .to change { RcaAuth.redis.get(key) }.from(nil).to(token)
      .and change { RcaAuth.redis.ttl(key) }.from(-2).to(ttl.minutes.to_i)
  end

  context "If the token is already expired" do
    before do
      token
      Timecop.freeze ttl.minutes.from_now
    end

    it "Will not blacklist the token" do
      expect(RcaAuth.redis).to_not receive(:set)

      RcaAuth::TokenBlacklistWriter.call(token:)
      expect(RcaAuth.redis.get(key)).to be_nil
    end
  end
end
