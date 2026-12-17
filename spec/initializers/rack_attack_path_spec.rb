require "rails_helper"

RSpec.describe "Rack::Attack path matching" do
  def discriminator(throttle, path, method: "POST", params: {})
    request = Rack::Attack::Request.new(Rack::MockRequest.env_for(path, method:, params:, "REMOTE_ADDR" => "203.0.113.7"))
    Rack::Attack.throttles.fetch(throttle).block.call(request)
  end

  %w[/login /login/ /login.json].each do |path|
    it "counts #{path} as a login" do
      expect(discriminator("logins/email", path, params: { email: "a@example.com" })).to eq("a@example.com")
    end
  end

  %w[/signup /signup/ /signup.json /join/example.json].each do |path|
    it "counts a POST to #{path} as a signup" do
      expect(discriminator("signup/ip", path)).to eq("203.0.113.7")
    end
  end

  it "doesn't count viewing a join page as a signup" do
    expect(discriminator("signup/ip", "/join/example", method: "GET")).to be_nil
  end
end
