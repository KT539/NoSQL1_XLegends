# Données de démonstration XLegend — idempotent : `bin/rails db:seed` peut être relancé.
#
# TODO : remplacer les noms de jeux, de cartes et les images par le vrai catalogue
# (illustrations autorisées ou originales, cf. CDC section 2).

# Répartition par collection : chaque rareté doit exister (CDC section 6)
CARDS_PER_RARITY = { "common" => 6, "rare" => 3, "epic" => 2, "legend" => 1 }.freeze

4.times do |g|
  game = Game.find_or_create_by!(name: "Collection #{g + 1}") do |record|
    record.description = "Description de la collection #{g + 1}"
  end

  number = 0
  CARDS_PER_RARITY.each do |rarity, count|
    count.times do
      number += 1
      Card.find_or_create_by!(game: game, number: number) do |card|
        card.name = "#{game.name} – Carte #{number}"
        card.rarity = rarity
        card.description = "Carte #{rarity} n°#{number} de #{game.name}"
        card.stats = { "attack" => rand(1..10), "health" => rand(1..10) }
      end
    end
  end
end

%w[alice bob].each do |username|
  User.find_or_create_by!(username: username) do |user|
    user.email = "#{username}@xlegend.test"
    user.password = "password"
  end
end

puts "Seed : #{Game.count} jeux, #{Card.count} cartes, #{User.count} joueurs"
