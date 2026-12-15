class OpeningsController < ApplicationController
  def index
  end

  def create
    cards_by_rarity = Card.all.to_a.group_by(&:rarity)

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