require "test_helper"

class UserTest < ActiveSupport::TestCase
  def build_user(username: "alice", email: "alice@xlegend.test",
                 password: "secret123", password_confirmation: "secret123")
    return User.new(
      username: username,
      email: email,
      password: password,
      password_confirmation: password_confirmation
    )
  end

  test "a valid account is created with the free booster stock" do
    user = build_user
    assert user.save
    assert_equal User::FREE_BOOSTERS, user.boosters
    assert_equal 0, user.coins
  end

  test "the password is hashed, never stored in plain text" do
    user = build_user
    user.save!

    document = User.collection.find(_id: user.id).first
    assert_not_includes document.to_s, "secret123"

    hashed_password = BCrypt::Password.new(document["password_digest"])
    assert hashed_password.is_password?("secret123")
  end

  test "a taken username is rejected regardless of case" do
    build_user.save!

    duplicate = build_user(username: "ALICE", email: "other@xlegend.test")
    assert_not duplicate.valid?
    assert duplicate.errors.added?(:username, :taken, value: "ALICE")
  end

  test "a taken email is rejected" do
    build_user.save!

    duplicate = build_user(username: "bob", email: "Alice@XLegend.test")
    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:email, :taken)
  end

  test "username and email are normalized" do
    user = build_user(username: "  alice  ", email: "  Alice@XLegend.TEST ")
    user.valid?
    assert_equal "alice", user.username
    assert_equal "alice@xlegend.test", user.email
  end

  test "email is optional" do
    assert build_user(username: "alice", email: "").save
    assert build_user(username: "bob", email: nil).save
  end

  test "username must respect length and allowed characters" do
    assert_not build_user(username: "ab").valid?
    assert_not build_user(username: "abcdefghijklmnopqrstu").valid? # 21 characters
    assert_not build_user(username: "alice!").valid?
  end

  test "password must be at least 8 characters and confirmed" do
    assert_not build_user(password: "short", password_confirmation: "short").valid?
    assert_not build_user(password_confirmation: "different").valid?
    assert_not build_user(password: nil, password_confirmation: nil).valid?
  end

  # tests the concurrent registration error, from Claude
  test "the MongoDB index rejects a duplicate that bypasses validations" do
    User.create_indexes
    build_user.save!

    duplicate = build_user(username: "Alice", email: nil)
    error = assert_raises(Mongo::Error::OperationFailure) do
      duplicate.save(validate: false)
    end
    assert_equal 11000, error.code
  end

  test "the MongoDB index allows several accounts without email" do
    User.create_indexes
    assert build_user(username: "alice", email: nil).save(validate: false)
    assert build_user(username: "bob", email: nil).save(validate: false)
  end

  test "a new user is a player, not an admin" do
    user = build_user
    user.save!
    assert_equal "player", user.role
    assert_not user.admin?
  end

  test "an unknown role is rejected" do
    user = build_user
    user.role = "superuser"
    assert_not user.valid?
  end

  test "reset_password! replaces the password with a random one" do
    user = build_user
    user.save!

    temporary_password = user.reset_password!
    user.reload

    assert_equal 12, temporary_password.length
    assert_not user.authenticate("secret123")
    assert user.authenticate(temporary_password)
  end

  test "reset_password! logs the player out everywhere" do
    user = build_user
    user.save!
    UserSession.create!(user: user, last_seen_at: Time.current)
    UserSession.create!(user: user, last_seen_at: Time.current)

    user.reset_password!

    assert_equal 0, user.user_sessions.count
  end
end
