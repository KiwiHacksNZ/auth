# Lets Doorkeeper verify PKCE (RFC 7636). Doorkeeper switches PKCE on by itself
# once these columns exist (AccessGrant.pkce_supported?). Clients that send no
# code_challenge keep working exactly as before. Orchard's SSO (openid-client)
# always sends a code_verifier, which is rejected as invalid_grant until then.
class EnablePkceOnOAuthAccessGrants < ActiveRecord::Migration[8.0]
  def change
    add_column :oauth_access_grants, :code_challenge, :string, null: true
    add_column :oauth_access_grants, :code_challenge_method, :string, null: true
  end
end
