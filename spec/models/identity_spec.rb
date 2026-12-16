require "rails_helper"

RSpec.describe Identity, type: :model do
  let(:identity) { create(:identity) }

  describe "#onboarding_step" do
    before { Flipper.enable(:identity_verification_required_2026_07_25, identity) }
    after { Flipper.disable(:identity_verification_required_2026_07_25) }

    it "returns :document when no verification exists" do
      expect(identity.onboarding_step).to eq(:document)
    end

    it "returns :address when verification is pending but no address" do
      create(:document_verification, identity: identity)
      expect(identity.onboarding_step).to eq(:address)
    end

    it "returns :submitted when verification exists and address is set" do
      create(:document_verification, identity: identity, status: :approved)
      address = create(:address, identity: identity)
      identity.update!(primary_address: address)
      expect(identity.onboarding_step).to eq(:submitted)
    end
  end

  describe "#needs_documents?" do
    before { Flipper.enable(:identity_verification_required_2026_07_25, identity) }
    after { Flipper.disable(:identity_verification_required_2026_07_25) }

    it "returns true when no verification exists" do
      expect(identity.needs_documents?).to be true
    end

    it "returns false once a verification is pending" do
      create(:document_verification, identity: identity)
      expect(identity.needs_documents?).to be false
    end

    it "returns false when identity verification is disabled" do
      Flipper.disable(:identity_verification_required_2026_07_25, identity)
      expect(identity.needs_documents?).to be false
    end
  end

  describe "#lock_account!" do
    it "revokes app access but leaves earlier revocation times alone" do
      identity = create(:identity)
      active = create(:oauth_token, resource_owner: identity)
      revoked_at = 2.days.ago.change(usec: 0)
      revoked = create(:oauth_token, resource_owner: identity, revoked_at:)

      identity.lock_account!

      expect(active.reload).to be_revoked
      expect(revoked.reload.revoked_at).to eq(revoked_at)
    end
  end

  describe "email safety" do
    it "rejects characters used for injection" do
      identity = build(:identity, primary_email: "x'!='y@example.com")
      expect(identity).not_to be_valid
      expect(identity.errors[:primary_email]).to be_present
    end

    it "accepts plus addresses and capitals" do
      expect(build(:identity, primary_email: "Kiki.Smith+test@example.com")).to be_valid
    end
  end
end
