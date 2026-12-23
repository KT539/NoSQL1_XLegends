# Used modules with ActiveSupport::Concern on Claude's suggestion
module Authentication
  extend ActiveSupport::Concern

  included do
    helper_method :current_user
    helper_method :current_user_session
    helper_method :logged_in?
  end

  private

  # returns the logged-in user, or nil if nobody is logged in.
  def current_user
    user_session = current_user_session

    if user_session == nil
      return nil
    end

    return user_session.user
  end

  # returns the UserSession of this browser, or nil if there is none
  def current_user_session
    if @current_user_session != nil
      return @current_user_session
    end

    session_id = session[:user_session_id]
    if session_id == nil
      return nil
    end

    user_session = UserSession.where(id: session_id).first

    if user_session == nil
      reset_session
      @session_ended = true
      return nil
    end

    if user_session.expired?
      user_session.delete
      reset_session
      @session_ended = true
      return nil
    end

    user_session.record_activity
    @current_user_session = user_session
    return @current_user_session
  end

  def logged_in?
    return current_user != nil
  end

  def log_in(user)
    reset_session

    user_session = UserSession.create!(
      user: user,
      ip_address: request.remote_ip,
      user_agent: request.user_agent,
      last_seen_at: Time.current
    )

    session[:user_session_id] = user_session.id.to_s
    @current_user_session = user_session
  end

  def log_out
    if current_user_session != nil
      current_user_session.delete
    end

    reset_session
    @current_user_session = nil
  end

  def redirect_if_logged_in
    if logged_in?
      redirect_to root_path, notice: "You are already logged in."
    end
  end

  def require_login
    if !logged_in?
      if @session_ended
        redirect_to new_session_path, alert: "Your session has ended. Please log in again."
      else
        redirect_to new_session_path
      end
    end
  end

  def require_admin
    if current_user == nil || !current_user.admin?
      redirect_to root_path, alert: "This page is reserved for administrators."
    end
  end
end
