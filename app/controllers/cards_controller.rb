class CardsController < ApplicationController
  def index

    # Order by name Alphabetiquement
    @games = Game.order(name: 1)

    # permit extracts le game_id des parametres de la  request
    @game_id = params.permit(:game_id)[:game_id]
    cards = Card.order(name: 1)

    if @game_id
      cards = cards.where(game_id: @game_id)
    end

    @cards = cards
  end
  def show
  end

  def image
    card = Card.find(params[:id])
    send_data card.render_svg, type: "image/svg+xml", disposition: "inline"
  end

end
