require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "Alice", password: "secret123")
  end

  def log_in_as(username, password)
    post session_path, params: { username: username, password: password }
  end

  test "a valid login opens the session" do
    log_in_as("Alice", "secret123")

    assert_redirected_to root_path
    assert_equal @user.user_sessions.first.id.to_s, session[:user_session_id]
  end

  test "the username is not case-sensitive" do
    log_in_as("  alice ", "secret123")

    assert_redirected_to root_path
    assert_equal 1, @user.user_sessions.count
  end

  test "a wrong password is refused" do
    log_in_as("Alice", "wrong_password")

    assert_response :unprocessable_content
    assert_nil session[:user_session_id]
    assert_select "p", text: "Invalid username or password."
  end

  test "an unknown username is refused with the same message" do
    log_in_as("nobody", "secret123")

    assert_response :unprocessable_content
    assert_nil session[:user_session_id]
    assert_select "p", text: "Invalid username or password."
  end

  test "logout closes the session" do
    log_in_as("Alice", "secret123")

    delete session_path

    assert_redirected_to new_session_path
    assert_nil session[:user_session_id]
    assert_equal 0, UserSession.count
  end

  test "a logged-in user is redirected away from the login page" do
    log_in_as("Alice", "secret123")

    get new_session_path
    assert_redirected_to root_path
  end
end
