# Used modules with ActiveSupport::Concern on Claude's suggestion
# Only the user id is stored in the session cookie ; Rails encrypts and signs it
module Authentication
  extend ActiveSupport::Concern

  included do
    helper_method :current_user
    helper_method :logged_in?
  end

  private

  # returns the logged-in user, or nil if nobody is logged in.
  def current_user
    if @current_user != nil
      return @current_user
    end

    if session[:user_id] != nil
      @current_user = User.where(id: session[:user_id]).first
    end

    return @current_user
  end

  def logged_in?
    return current_user != nil
  end

  def log_in(user)
    reset_session
    session[:user_id] = user.id.to_s
    @current_user = user
  end

  def log_out
    reset_session
    @current_user = nil
  end

  def redirect_if_logged_in
    if logged_in?
      redirect_to root_path, notice: "You are already logged in."
    end
  end

  def require_login
    if !logged_in?
      redirect_to new_session_path
    end
  end

  def require_admin
    if current_user == nil || !current_user.admin?
      redirect_to root_path, alert: "This page is reserved for administrators."
    end
  end
end
