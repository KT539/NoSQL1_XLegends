require "test_helper"

# Sessions end by themselves after UserSession::IDLE_TIMEOUT without activity.
class SessionExpirationTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "alice", password: "secret123")
    post session_path, params: { username: "alice", password: "secret123" }
  end

  # Any page reserved for logged-in users.
  def visit_protected_page
    get cards_path
  end

  test "a session expires after IDLE_TIMEOUT without activity" do
    travel UserSession::IDLE_TIMEOUT + 1.minute do
      visit_protected_page

      assert_redirected_to new_session_path
      assert_equal "Your session has ended. Please log in again.", flash[:alert]
      assert_equal 0, UserSession.count
    end
  end

  test "activity keeps the session alive" do
    travel 90.minutes do
      visit_protected_page
      assert_response :success
    end

    # 3 hours after login, but only 90 minutes after the last activity.
    travel 3.hours do
      visit_protected_page
      assert_response :success
    end
  end

  test "a session deleted from the database logs the browser out" do
    UserSession.delete_all

    visit_protected_page

    assert_redirected_to new_session_path
    assert_equal "Your session has ended. Please log in again.", flash[:alert]
  end
end
