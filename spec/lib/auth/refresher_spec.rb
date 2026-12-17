# frozen_string_literal: true

RSpec.describe RcaAuth::Refresher do
  let(:new_tokens) { { access_token: "new_access_token", refresh_token: "new_refresh_token" } }
  let!(:old_tokens) { RcaAuth::Authorizer.call(user_info:) }
  let(:refreshed_tokens) { RcaAuth::Refresher.call(user_info:, **old_tokens) }
  let(:user_info) { { id: 323, name: "John Doe" } }

  before do
    allow(RcaAuth::Authorizer).to receive(:call).and_return(new_tokens)
    allow(RcaAuth::TokenConfirmer).to receive(:call)
  end

  it "Calls the token verification service and returns the newly provisioned tokens" do
    expect(refreshed_tokens).to match(new_tokens)

    expect(RcaAuth::TokenConfirmer).to have_received(:call).with(
      action: RcaAuth::TOKEN_ACTION_AUTHENTICATION,
      skip_expiration_check: true,
      token: old_tokens.fetch(:access_token),
    )

    expect(RcaAuth::TokenConfirmer).to have_received(:call).with(
      action: RcaAuth::TOKEN_ACTION_AUTHENTICATION_REFRESH,
      token: old_tokens.fetch(:refresh_token),
    )

    expect(RcaAuth::Authorizer).to have_received(:call).with(user_info:)
  end

  context "When an error occurs during token verification" do
    let(:error) { StandardError.new("Invalid token") }

    before do
      allow(RcaAuth::TokenConfirmer).to receive(:call).and_raise(error)
    end

    it "Raises the error" do
      expect { refreshed_tokens }.to raise_error(error)
      expect(RcaAuth::Authorizer).to_not have_received(:call)
    end
  end

  context "When refresh grace is enabled and an idempotency key is supplied" do
    let(:idempotency_key) { "idem-#{rand(10_000)}" }
    let(:refreshed_tokens) do
      RcaAuth::Refresher.call(idempotency_key:, user_info:, **old_tokens)
    end

    before do
      RcaAuth.refresh_grace_enabled = true
      allow(RcaAuth::RefreshGraceReplayer).to receive(:call)
      allow(RcaAuth::RefreshGraceWriter).to receive(:call)
    end

    it "Returns the minted tokens and writes a grace record" do
      expect(refreshed_tokens).to match(new_tokens)

      expect(RcaAuth::RefreshGraceWriter).to have_received(:call).with(
        consumed_refresh_token: old_tokens.fetch(:refresh_token),
        idempotency_key:,
        tokens: new_tokens,
      )
    end

    context "But recording the grace record fails" do
      it "Still returns the minted tokens and logs when the writer raises" do
        allow(RcaAuth::RefreshGraceWriter).to receive(:call).and_raise(StandardError)
        expect(RcaAuth.logger).to receive(:warn)

        expect(refreshed_tokens).to match(new_tokens)
      end

      it "Still returns the minted tokens and logs when the grace flag lookup raises" do
        allow(RcaAuth).to receive(:refresh_grace_enabled?).and_raise(StandardError)
        expect(RcaAuth.logger).to receive(:warn)

        expect(refreshed_tokens).to match(new_tokens)
      end
    end

    context "But the refresh token was already used" do
      before do
        allow(RcaAuth::TokenConfirmer).to receive(:call)
          .and_raise(RcaAuth::TokenAlreadyUsedError)
      end

      context "And a matching grace record exists" do
        before { allow(RcaAuth::RefreshGraceReplayer).to receive(:call).and_return(new_tokens) }

        it "Returns the replayed token pair without re-raising or minting a new pair" do
          expect(refreshed_tokens).to match(new_tokens)

          expect(RcaAuth::RefreshGraceReplayer).to have_received(:call).with(
            idempotency_key:,
            presented_refresh_token: old_tokens.fetch(:refresh_token),
          )
          expect(RcaAuth::Authorizer).to_not have_received(:call)
        end
      end

      context "And no matching grace record exists" do
        before { allow(RcaAuth::RefreshGraceReplayer).to receive(:call).and_return(nil) }

        it "Re-raises the error" do
          expect { refreshed_tokens }.to raise_error(RcaAuth::TokenAlreadyUsedError)
        end
      end
    end
  end

  context "When refresh grace is disabled" do
    let(:idempotency_key) { "idem-#{rand(10_000)}" }
    let(:refreshed_tokens) do
      RcaAuth::Refresher.call(idempotency_key:, user_info:, **old_tokens)
    end

    before do
      RcaAuth.refresh_grace_enabled = false
      allow(RcaAuth::RefreshGraceReplayer).to receive(:call)
      allow(RcaAuth::RefreshGraceWriter).to receive(:call)
      allow(RcaAuth::TokenConfirmer).to receive(:call)
        .and_raise(RcaAuth::TokenAlreadyUsedError)
    end

    it "Re-raises on reuse and never touches the grace record" do
      expect { refreshed_tokens }.to raise_error(RcaAuth::TokenAlreadyUsedError)
      expect(RcaAuth::RefreshGraceReplayer).to_not have_received(:call)
      expect(RcaAuth::RefreshGraceWriter).to_not have_received(:call)
    end
  end

  context "When the signing algorithm is not HMAC" do
    let(:idempotency_key) { "idem-#{rand(10_000)}" }
    let(:refreshed_tokens) do
      RcaAuth::Refresher.call(idempotency_key:, user_info:, **old_tokens)
    end

    before do
      RcaAuth.refresh_grace_enabled = true
      RcaAuth.jwt_signing_algorithm = "ES256"
      allow(RcaAuth::RefreshGraceReplayer).to receive(:call)
      allow(RcaAuth::RefreshGraceWriter).to receive(:call)
      allow(RcaAuth::TokenConfirmer).to receive(:call)
        .and_raise(RcaAuth::TokenAlreadyUsedError)
    end

    it "Re-raises on reuse and never touches the grace record" do
      expect { refreshed_tokens }.to raise_error(RcaAuth::TokenAlreadyUsedError)
      expect(RcaAuth::RefreshGraceReplayer).to_not have_received(:call)
      expect(RcaAuth::RefreshGraceWriter).to_not have_received(:call)
    end
  end

  context "When no idempotency key is supplied" do
    before do
      RcaAuth.refresh_grace_enabled = true
      allow(RcaAuth::RefreshGraceReplayer).to receive(:call)
      allow(RcaAuth::RefreshGraceWriter).to receive(:call)
      allow(RcaAuth::TokenConfirmer).to receive(:call)
        .and_raise(RcaAuth::TokenAlreadyUsedError)
    end

    it "Re-raises on reuse and never touches the grace record" do
      expect { refreshed_tokens }.to raise_error(RcaAuth::TokenAlreadyUsedError)
      expect(RcaAuth::RefreshGraceReplayer).to_not have_received(:call)
      expect(RcaAuth::RefreshGraceWriter).to_not have_received(:call)
    end
  end
end
