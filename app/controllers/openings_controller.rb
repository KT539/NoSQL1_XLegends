class OpeningsController < ApplicationController
  before_action :require_login

  class CooldownError < StandardError; end

  def index
    @games = Game.all.to_a
    @cooldown_seconds = cooldown_seconds(current_user)
  end

  def show
    @opening = current_user.openings.where(id: params[:id].to_s).first
    return head :not_found unless @opening && @opening.game

    @cards = @opening.cards
    return head :not_found if @cards.any?(&:nil?)

    @total_cards = @opening.game.cards.count
  end

  def create
    game = Game.where(id: params[:game_id].to_s).first
    return head :not_found unless game

    cards_by_rarity = game.cards.to_a.group_by(&:rarity)
    available_rarities = cards_by_rarity.keys & Card::RARITIES.keys
    return head 422 if available_rarities.empty?

    cards = Array.new(Opening::CARDS_PER_BOOSTER) do
      rarity = random_rarity(available_rarities)
      cards_by_rarity[rarity].sample
    end

    opening = nil

    User.transaction do
      user = User.find(current_user.id)

      raise CooldownError if cooldown_seconds(user).positive?

      user.inc(total_openings: 1)
      opening = user.openings.create!(game: game, card_ids: cards.map(&:id))

      cards.each do |card|
        inventory = user.inventories.where(card_id: card.id).first

        if inventory
          inventory.inc(quantity: 1)
        else
          user.inventories.create!(card: card, quantity: 1)
        end
      end
    end

    redirect_to opening_path(opening), status: :see_other
  rescue CooldownError
    redirect_to root_path, status: :see_other
  end

  private

  def cooldown_seconds(user)
    last_opening = user.openings.order_by(created_at: :desc).first
    return 0 unless last_opening

    [(last_opening.created_at + 5.seconds - Time.current).ceil, 0].max
  end

  def random_rarity(available_rarities)
    pool = Card::RARITIES.flat_map do |rarity, data|
      available_rarities.include?(rarity) ? [rarity] * data[:weight] : []
    end

    pool.sample
  end
end