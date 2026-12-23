class MessagesController < ApplicationController
  before_action :require_user
  before_action :load_other_user, only: %i[show create]

  def index
    user_id = current_user.id
    participant_ids = Message.any_of({ sender_id: user_id }, { receiver_id: user_id })
                             .order_by(created_at: :desc, _id: :desc)
                             .pluck(:sender_id, :receiver_id)
                             .map { |sender_id, receiver_id| sender_id == user_id ? receiver_id : sender_id }
                             .uniq
    users_by_id = User.in(id: participant_ids).index_by(&:id)
    @conversation_partners = participant_ids.filter_map { |id| users_by_id[id] }

    @username_search_text = params[:recipient].to_s.strip
    if @username_search_text.present?
      username_prefix = /\A#{Regexp.escape(@username_search_text)}/i
      @matching_players = User.where(username: username_prefix).ne(id: user_id)
                              .order_by(username: :asc).limit(10).to_a
    end
  end

  def show
    @message = Message.new
    load_messages
  end

  def create
    message_params = params.expect(message: [:content])
    @message = Message.new(content: message_params[:content], sender: current_user, receiver: @other_user)

    if @message.save
      redirect_to message_conv_path(username: @other_user.username)
    else
      load_messages
      render :show, status: :unprocessable_content
    end
  end

  private

  def require_user
    head :unauthorized unless logged_in?
  end

  def load_other_user
    @other_user = User.where(username: params[:username]).first
    if @other_user.nil? || @other_user.id == current_user.id
      head :not_found
    end
  end

  def load_messages
    user_id = current_user.id
    other_user_id = @other_user.id

    @messages = Message.any_of(
      { sender_id: user_id, receiver_id: other_user_id },
      { sender_id: other_user_id, receiver_id: user_id }
    ).order(created_at: :asc, _id: :asc)
  end
end
