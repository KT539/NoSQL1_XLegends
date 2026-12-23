module Admin
  class UsersController < BaseController
    MAX_RESULTS = 50

    def index
      @search = params[:search].to_s.strip
      @users = User.order_by(username: :asc).limit(MAX_RESULTS)

      if @search != ""
        # Regexp.escape: the search text is used as plain text, not as a regex, from Claude
        @users = @users.where(username: /#{Regexp.escape(@search)}/i)
      end
    end

    def reset_password
      user = User.where(id: params[:id]).first

      if user == nil
        redirect_to admin_users_path, alert: "This user does not exist."
        return
      end

      if user.admin?
        redirect_to admin_users_path, alert: "The password of an admin cannot be reset from the app."
        return
      end

      temporary_password = user.reset_password!

      # the temporary password is shown once, then forgotten
      flash[:temporary_password] = temporary_password
      flash[:temporary_password_user] = user.username
      redirect_to admin_users_path(search: user.username)
    end

    # Logs a player out of every browser
    def revoke_sessions
      user = User.where(id: params[:id]).first

      if user == nil
        redirect_to admin_users_path, alert: "This user does not exist."
        return
      end

      # admins are not managed from the app
      if user.admin?
        redirect_to admin_users_path, alert: "The sessions of an admin cannot be revoked from the app."
        return
      end

      user.user_sessions.delete_all
      redirect_to admin_users_path(search: user.username), notice: "All the sessions of #{user.username} have been revoked."
    end
  end
end
