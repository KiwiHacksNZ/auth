# frozen_string_literal: true

module SessionsHelper
  include SafeUrlValidation

  class AccountLockedError < StandardError; end

  def sign_in(identity:, fingerprint_info: {}, impersonate: false)
    raise(AccountLockedError, "Your KiwiHacks account has been locked.") if identity.locked?

    # Preserve fingerprint info from session if not passed
    fingerprint_info = session[:fingerprint_info] if fingerprint_info.blank? && session[:fingerprint_info].present?

    # Preserve flow data before resetting session
    return_to = session[:return_to]

    reset_session

    # Restore flow data after session reset
    session[:return_to] = return_to if return_to.present?

    session_token = SecureRandom.urlsafe_base64
    session_duration = 1.month
    expires_at = session_duration.seconds.from_now
    cookies.encrypted[:session_token] = {
      value: session_token,
      expires: expires_at,
      httponly: true,
      secure: !Rails.env.development? && !Rails.env.test?,
      same_site: :lax
    }
    ident_session = identity.sessions.build(
      session_token:,
      fingerprint: fingerprint_info[:fingerprint],
      device_info: fingerprint_info[:device_info],
      os_info: fingerprint_info[:os_info],
      timezone: fingerprint_info[:timezone],
      ip: fingerprint_info[:ip],
      expires_at:
    )

    ident_session.save!
    self.current_identity = identity

    ident_session
  end

  def ensure_no_user!
    return unless identity_signed_in?

    # A second tab, back button or double submit can land here mid-flow; finish the trip
    # to the client app instead of stranding the user on our home page.
    if (return_to = pending_return_to)
      redirect_to return_to
    else
      flash[:info] = "you're already logged in, silly!"
      redirect_to root_path
    end
  end

  def pending_return_to = url_from(@attempt&.return_to) || url_from(params[:return_to])

  def signed_in? = !current_identity.nil?

  def current_identity=(identity)
    @current_identity = identity
  end

  def current_identity
    @current_identity ||= current_session&.identity
  end

  def current_session
    return @current_session if defined?(@current_session)

    session_token = cookies.encrypted[:session_token]

    return nil if session_token.nil?

    # Find a valid session (not expired) using the session token
    @current_session = IdentitySession.not_expired.find_by(session_token:)
  end

  def sign_out
    session = current_identity
      &.sessions
      &.find_by(session_token: cookies.encrypted[:session_token])

    if session
      session.update(signed_out_at: Time.current, expires_at: Time.current)
      session.create_activity :sign_out, owner: current_identity, recipient: current_identity
    end

    cookies.delete(:session_token)
    cookies.delete(:signed_user)
    self.current_identity = nil

    reset_session
  end

  def sign_out_of_all_sessions(identity = current_identity)
    # Destroy all the sessions except the current session
    identity
      &.sessions
      &.where&.not(id: current_session&.id)
      &.update_all(signed_out_at: Time.current, expires_at: Time.current)
  end
end
