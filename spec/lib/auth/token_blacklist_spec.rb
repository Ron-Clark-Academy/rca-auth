RSpec.describe RcaAuth::TokenBlacklist do
  let(:token) { "dsf43rdfdsaf.fdsaf43r" }
  let(:key) { RcaAuth.blacklist_key_for_token(token) }
  let(:duration) { 100 }

  before do
    Timecop.freeze
    expect(RcaAuth::JwtTokenTtlCalculator).to receive(:call).with(token:)
      .and_return duration
    RcaAuth::TokenBlacklistWriter.call(token:)
  end

  it "Confirms that token is in Blacklist" do
    expect(RcaAuth::TokenBlacklist.contains?(token:)).to eq true
  end

  context "When duration has passed" do
    before { Timecop.freeze((duration + 1).seconds.from_now) }

    after { Timecop.return }

    it "Will not blacklist token" do
      expect(RcaAuth::TokenBlacklist.contains?(token:)).to eq false
    end
  end
end
