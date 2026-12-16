# registration creates the account, then logs the user in right away.
class RegistrationsController < ApplicationController
  # MongoDB error code for a duplicate key in a unique index, from Claude
  DUPLICATE_KEY_ERROR = 11000

  before_action :redirect_if_logged_in

  def new
    @user = User.new
  end

  def create
    @user = User.new(registration_params)

    if save_user
      log_in(@user)
      redirect_to root_path, notice: "Welcome #{@user.username}, your account has been created!"
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  def registration_params
    return params.require(:user).permit(:username, :email, :password, :password_confirmation)
  end

  # The validations check that the username is free, but another user could
  # register the same username just after that check. In that case the
  # MongoDB unique index rejects the insert and we show a normal form error, from Claude
  def save_user
    begin
      return @user.save
    rescue Mongo::Error::OperationFailure => error
      if error.code != DUPLICATE_KEY_ERROR
        raise
      end

      # The other account now exists, so running the validations again
      # adds the "has already been taken" error to the form.
      if @user.valid?
        @user.errors.add(:base, "This account already exists.")
      end

      return false
    end
  end
end
