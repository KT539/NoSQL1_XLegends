require "test_helper"

# Revocation of sessions by an admin.
# open_session simulates several browsers, each with its own cookies.
class Admin::UserSessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(username: "boss", password: "secret123", role: "admin")
    @player = User.create!(username: "alice", password: "secret123")
  end

  def new_browser_logged_in_as(user)
    browser = open_session
    browser.post session_path, params: { username: user.username, password: "secret123" }
    return browser
  end

  # True if this browser can still open a page reserved for logged-in users.
  def still_logged_in?(browser)
    browser.get cards_path
    return browser.response.status == 200
  end

  test "a player cannot see the sessions page" do
    player = new_browser_logged_in_as(@player)

    player.get admin_user_sessions_path

    assert_equal root_path, URI(player.response.location).path
  end

  test "an admin sees every active session" do
    new_browser_logged_in_as(@player)
    admin = new_browser_logged_in_as(@admin)

    admin.get admin_user_sessions_path

    assert_equal 200, admin.response.status
    assert_includes admin.response.body, "alice"
    assert_includes admin.response.body, "boss"
  end

  test "an admin can search the sessions of a player" do
    bob = User.create!(username: "bob", password: "secret123")
    new_browser_logged_in_as(@player)
    new_browser_logged_in_as(bob)
    admin = new_browser_logged_in_as(@admin)

    admin.get admin_user_sessions_path, params: { search: "ALI" }

    assert_includes admin.response.body, "alice"
    assert_not_includes admin.response.body, "bob"
  end

  test "revoking a session logs that browser out" do
    player = new_browser_logged_in_as(@player)
    admin = new_browser_logged_in_as(@admin)

    admin.delete admin_user_session_path(@player.user_sessions.first)

    assert_not still_logged_in?(player)
    assert_equal "Your session has ended. Please log in again.", player.flash[:alert]
    assert still_logged_in?(admin)
  end

  test "revoking all the sessions of a player logs every browser out" do
    laptop = new_browser_logged_in_as(@player)
    phone = new_browser_logged_in_as(@player)
    admin = new_browser_logged_in_as(@admin)

    admin.delete revoke_sessions_admin_user_path(@player)

    assert_equal 0, @player.user_sessions.count
    assert_not still_logged_in?(laptop)
    assert_not still_logged_in?(phone)
  end

  test "resetting the password of a player logs them out everywhere" do
    player = new_browser_logged_in_as(@player)
    admin = new_browser_logged_in_as(@admin)

    admin.patch reset_password_admin_user_path(@player)

    assert_not still_logged_in?(player)
  end

  test "the sessions of another admin cannot be revoked" do
    other_admin = User.create!(username: "boss2", password: "secret123", role: "admin")
    other_admin_browser = new_browser_logged_in_as(other_admin)
    admin = new_browser_logged_in_as(@admin)

    admin.delete admin_user_session_path(other_admin.user_sessions.first)
    admin.delete revoke_sessions_admin_user_path(other_admin)

    assert still_logged_in?(other_admin_browser)
  end

  test "an admin revoking their own session is logged out" do
    admin = new_browser_logged_in_as(@admin)

    admin.delete admin_user_session_path(@admin.user_sessions.first)

    assert_equal new_session_path, URI(admin.response.location).path
    assert_not still_logged_in?(admin)
  end
end
