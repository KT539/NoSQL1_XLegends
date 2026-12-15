class CardsController < ApplicationController
  def index
    @cards = Card.all.order(name: 1)
  end
  def show
  end

end
