class OpeningsController < ApplicationController
  def index
    @games = Game.all.to_a
  end

  def create
    @games = Game.all.to_a

    @game = @games.find do |game|
      game.id.to_s == params[:game_id]
    end

    cards_by_rarity = @game.cards.to_a.group_by(&:rarity)

    @cards = Array.new(Opening::CARDS_PER_BOOSTER) do
      rarity = random_rarity
      cards_by_rarity[rarity].sample
    end

    @cards.each_with_index do |card, index|
      puts "#{card.name} (#{card.rarity})"
    end
  end

  private
  def random_rarity
    pool = Card::RARITIES.flat_map do |rarity, data|
      [rarity] * data[:weight]
    end

    pool.sample
  end
end