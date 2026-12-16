class OpeningsController < ApplicationController
  def index
    @games = Game.all.to_a
  end

  def create
    game = Game.all.to_a.find do |game|
      game.id.to_s == params[:game_id]
    end

    cards_by_rarity = game.cards.to_a.group_by(&:rarity)

    Opening::CARDS_PER_BOOSTER.times do
      card = cards_by_rarity[random_rarity].sample
      puts "#{card.name} (#{card.rarity})"
    end

    head :no_content
  end

  private

  def random_rarity
    pool = Card::RARITIES.flat_map do |rarity, data|
      [rarity] * data[:weight]
    end

    pool.sample
  end
end