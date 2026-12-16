class MessagesController < ApplicationController
  before_action :require_user

  def index
    sender_ids = Message.where(receiver_id: current_user.id)
                        .order_by(created_at: :desc, _id: :desc)
                        .only(:sender_id)
                        .map(&:sender_id)
                        .uniq
    senders_by_id = User.in(id: sender_ids).index_by(&:id)
    @senders = sender_ids.filter_map { |id| senders_by_id[id] }
  end

  def show
    @other_user = User.where(id: params[:user_id]).first
    head :not_found if @other_user.nil? || @other_user.id == current_user.id
  end

  private

  def require_user
    head :unauthorized unless logged_in?
  end
end
