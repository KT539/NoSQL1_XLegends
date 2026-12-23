require "test_helper"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = User.create!(username: "Alice", password: "secret123")
    @bob = User.create!(username: "Bob", password: "secret123")
    sign_in(@alice)
  end

  test "a player can find a recipient and send the first message" do
    bob_chat = message_conv_path(username: @bob.username)

    get messages_path
    assert_select "details summary", text: "New message"
    assert_select "p", text: "No messages found"

    get messages_path, params: { recipient: " bo " }
    assert_select "details[open] a[href='#{bob_chat}']", text: "Bob"

    assert_no_difference "Message.count" do
      get bob_chat
      assert_response :success
      assert_select "form[action='#{bob_chat}'] input[name='message[content]']"
    end

    assert_difference "Message.count", 1 do
      post bob_chat, params: { message: { content: "Hi Bob!" } }
    end
    assert_redirected_to bob_chat

    get messages_path
    assert_select "a[href='#{bob_chat}']", text: "Bob", count: 1

    delete session_path
    sign_in(@bob)

    get messages_path
    assert_select "a[href='#{message_conv_path(username: @alice.username)}']", text: "Alice", count: 1
  end

  test "a player cannot select themselves as a recipient" do
    get messages_path, params: { recipient: "ali" }

    assert_response :success
    assert_select "p", text: "No matching players found."
    assert_select "a[href='#{message_conv_path(username: @alice.username)}']", count: 0
  end

  test "conversations list each player once in order of most recent activity" do
    carol = User.create!(username: "Carol", password: "secret123")
    dave = User.create!(username: "Dave", password: "secret123")
    now = Time.current
    Message.create!(sender: @bob, receiver: @alice, content: "Hello", created_at: now - 3.minutes)
    Message.create!(sender: carol, receiver: @alice, content: "Hi Alice", created_at: now - 2.minutes)
    Message.create!(sender: @alice, receiver: @bob, content: "Hi Bob", created_at: now - 1.minute)
    Message.create!(sender: @bob, receiver: dave, content: "Hi Dave", created_at: now)

    get messages_path

    assert_response :success
    assert_select "a[href^='/messages/']", count: 2 do |links|
      assert_equal %w[Bob Carol], links.map(&:text)
    end
  end

  private

  def sign_in(user)
    post session_path, params: { username: user.username, password: "secret123" }
    assert_redirected_to root_path
  end
end
