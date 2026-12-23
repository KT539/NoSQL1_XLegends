# Admin page listing every active session, to revoke them.
# Revoking = deleting the UserSession document: that browser is logged out
# on its next request.
module Admin
  class UserSessionsController < BaseController
    MAX_RESULTS = 100

    def index
      @search = params[:search].to_s.strip
      @user_sessions = UserSession.active.order_by(last_seen_at: :desc).limit(MAX_RESULTS)

      # from Claude
      if @search != ""
        # Regexp.escape: the search text is used as plain text, not as a regex.
        matching_users = User.where(username: /#{Regexp.escape(@search)}/i)
        matching_user_ids = matching_users.pluck(:id)
        @user_sessions = @user_sessions.where(user_id: { "$in" => matching_user_ids })
      end

      # groups all the user sessions in one query
      @user_sessions = @user_sessions.includes(:user)
    end

    def destroy
      user_session = UserSession.where(id: params[:id]).first

      if user_session == nil
        redirect_to admin_user_sessions_path, alert: "This session does not exist anymore."
        return
      end

      # revokes the session
      if user_session == current_user_session
        log_out
        redirect_to new_session_path
        return
      end

      # admins are not managed from the app.
      if user_session.user.admin?
        redirect_to admin_user_sessions_path, alert: "The sessions of an admin cannot be revoked from the app."
        return
      end

      user_session.delete
      redirect_to admin_user_sessions_path(search: params[:search]), notice: "The session of #{user_session.user.username} on #{user_session.device_name} has been revoked."
    end
  end
end
