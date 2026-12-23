require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  def registration_params(username: "alice", email: "alice@xlegend.test",
                          password: "secret123", password_confirmation: "secret123")
    return {
      user: {
        username: username,
        email: email,
        password: password,
        password_confirmation: password_confirmation
      }
    }
  end

  test "a valid registration creates the account and logs the user in" do
    post registration_path, params: registration_params

    user = User.find_by(username: "alice")
    assert_equal 1, User.count
    assert_redirected_to root_path
    assert_equal user.user_sessions.first.id.to_s, session[:user_session_id]
  end

  test "a duplicate username is rejected" do
    User.create!(username: "alice", password: "secret123")

    post registration_path, params: registration_params(username: "Alice", email: "")

    assert_equal 1, User.count
    assert_response :unprocessable_content
    assert_nil session[:user_session_id]
    assert_select "#error_explanation li", text: /Username has already been taken/ # from Claude
  end

  test "a mismatched password confirmation is rejected" do
    post registration_path, params: registration_params(password_confirmation: "something_else")

    assert_equal 0, User.count
    assert_response :unprocessable_content
  end

  test "game fields cannot be set from the form" do
    params = registration_params
    params[:user][:boosters] = 999
    params[:user][:coins] = 999

    post registration_path, params: params

    user = User.find_by(username: "alice")
    assert_equal User::FREE_BOOSTERS, user.boosters
    assert_equal 0, user.coins
  end

  test "the admin role cannot be set from the form" do
    params = registration_params
    params[:user][:role] = "admin"

    post registration_path, params: params

    user = User.find_by(username: "alice")
    assert_equal "player", user.role
  end
end
