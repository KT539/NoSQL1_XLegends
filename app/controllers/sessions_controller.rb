class SessionsController < ApplicationController
  INVALID_CREDENTIALS_MESSAGE = "Invalid username or password."

  skip_before_action :require_login, only: [:new, :create]
  before_action :redirect_if_logged_in, only: [:new, :create]

  # only allows 10 login attempts per 3 minutes, to counter brute-forcing attacks
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { too_many_attempts }

  def new
  end

  def create
    @username = params[:username].to_s.strip
    user = find_user_by_username(@username)

    if user != nil && user.authenticate(params[:password].to_s)
      log_in(user)
      redirect_to root_path
    else
      flash.now[:alert] = INVALID_CREDENTIALS_MESSAGE
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    log_out
    redirect_to new_session_path
  end

  private

  # # uniqueness protection, uses the same case-sensitive collation as the database username index, from Claude
  def find_user_by_username(username)
    if username.empty?
      return nil
    end

    return User.where(username: username).collation(locale: "en", strength: 2).first
  end

  def too_many_attempts
    redirect_to new_session_path, alert: "Too many login attempts. Please try again in a few minutes."
  end
end
