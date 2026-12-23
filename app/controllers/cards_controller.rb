class CardsController < ApplicationController
  def index

    # Order by name Alphabetiquement
    @games = Game.order(name: 1)

    # permit extracts le game_id des parametres de la  request
    @game_id = params.permit(:game_id)[:game_id]
    cards = Card.all

    if @game_id
      cards = cards.where(game_id: @game_id)
    end

    rarity_order = ["legend", "epic", "rare", "common"]
    @cards = cards.sort_by do |card|
      rank = rarity_order.index(card.rarity) || rarity_order.length
      [rank, card.name]
    end

    @card_quantities = current_user.inventories.where(:quantity.gt => 0)
                                   .pluck(:card_id, :quantity)
                                   .to_h


    @total_card_count = @cards.size
    @owned_card_count = @cards.count { |card| @card_quantities.key?(card.id) }

    if @total_card_count.zero?
      @completion_percentage = 0
    else
      @completion_percentage = @owned_card_count * 100.0 / @total_card_count
    end
  end
  def show
  end

  def image
    card = Card.find(params[:id])
    send_data card.render_svg, type: "image/svg+xml", disposition: "inline"
  end

end
