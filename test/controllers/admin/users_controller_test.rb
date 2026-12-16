require "test_helper"

class Admin::UsersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(username: "boss", password: "secret123", role: "admin")
    @player = User.create!(username: "alice", password: "secret123")
  end

  def log_in_as(user)
    post session_path, params: { username: user.username, password: "secret123" }
  end

  test "a visitor is sent to the login page" do
    get admin_users_path
    assert_redirected_to new_session_path
  end

  test "a player cannot open the admin pages" do
    log_in_as(@player)

    get admin_users_path
    assert_redirected_to root_path

    patch reset_password_admin_user_path(@player)
    assert_redirected_to root_path
    assert @player.reload.authenticate("secret123")
  end

  test "an admin sees the list of users" do
    log_in_as(@admin)

    get admin_users_path

    assert_response :success
    assert_select "li", text: /alice/
    assert_select "li", text: /boss/
  end

  test "an admin can search a username" do
    User.create!(username: "bob", password: "secret123")
    log_in_as(@admin)

    get admin_users_path, params: { search: "AL" }

    assert_select "li", text: /alice/
    assert_select "li", text: /bob/, count: 0
  end

  test "an admin resets the password of a player and sees the new one once" do
    log_in_as(@admin)

    patch reset_password_admin_user_path(@player)

    assert_redirected_to admin_users_path(search: "alice")
    temporary_password = flash[:temporary_password]
    @player.reload
    assert_not @player.authenticate("secret123")
    assert @player.authenticate(temporary_password)

    follow_redirect!
    assert_select "[role=status] p", text: temporary_password

    # The next page does not show it anymore.
    get admin_users_path
    assert_select "p", text: temporary_password, count: 0
  end

  test "the player can log in with the temporary password" do
    log_in_as(@admin)
    patch reset_password_admin_user_path(@player)
    temporary_password = flash[:temporary_password]
    delete session_path

    post session_path, params: { username: "alice", password: temporary_password }

    assert_redirected_to root_path
  end

  test "the password of an admin cannot be reset from the app" do
    other_admin = User.create!(username: "boss2", password: "secret123", role: "admin")
    log_in_as(@admin)

    patch reset_password_admin_user_path(other_admin)

    assert_redirected_to admin_users_path
    assert other_admin.reload.authenticate("secret123")
  end
end
