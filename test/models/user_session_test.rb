require "test_helper"

class UserSessionTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(username: "alice", password: "secret123")
  end

  def create_session(last_seen_at: Time.current, user_agent: "")
    return UserSession.create!(user: @user, last_seen_at: last_seen_at, user_agent: user_agent)
  end

  test "a recent session is not expired" do
    user_session = create_session(last_seen_at: 1.hour.ago)
    assert_not user_session.expired?
  end

  test "a session without activity for longer than IDLE_TIMEOUT is expired" do
    user_session = create_session(last_seen_at: 3.hours.ago)
    assert user_session.expired?
  end

  test "active only returns the sessions that are not expired" do
    recent = create_session(last_seen_at: 10.minutes.ago)
    create_session(last_seen_at: 3.hours.ago)

    assert_equal [recent], UserSession.active.to_a
  end

  test "record_activity saves last_seen_at only every few minutes" do
    user_session = create_session(last_seen_at: 1.minute.ago)
    user_session.record_activity
    assert user_session.reload.last_seen_at < 30.seconds.ago

    user_session = create_session(last_seen_at: 10.minutes.ago)
    user_session.record_activity
    assert user_session.reload.last_seen_at > 30.seconds.ago
  end

  test "MongoDB has a TTL index that deletes inactive sessions" do
    UserSession.create_indexes

    ttl_index = nil
    UserSession.collection.indexes.each do |index|
      if index["key"] == { "last_seen_at" => 1 }
        ttl_index = index
      end
    end

    assert ttl_index != nil
    assert_equal UserSession::IDLE_TIMEOUT.to_i, ttl_index["expireAfterSeconds"]
  end

  test "deleting a user deletes their sessions" do
    create_session
    @user.destroy

    assert_equal 0, UserSession.count
  end

  test "device_name describes the browser and the system" do
    firefox = "Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0"
    android_chrome = "Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 Chrome/140.0 Mobile Safari/537.36"

    assert_equal "Firefox on Linux", create_session(user_agent: firefox).device_name
    assert_equal "Chrome on Android", create_session(user_agent: android_chrome).device_name
  end
end
