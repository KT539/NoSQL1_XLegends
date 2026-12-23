require "fileutils"
require "json"
require "tempfile"

namespace :cards do
  desc "Génère les cartes des catalogues au format SVG dans tmp/generated_cards"
  task generate: :environment do
    renderer = CardSvgRenderer.new
    output = Rails.root.join("tmp/generated_cards")

    CardCatalogues::ALL.each do |collection|
      name = collection.fetch(:name)
      catalogue = Rails.root.join("db/seeds", collection.fetch(:file))
      cards = JSON.parse(catalogue.read)
      numbers = cards.map { |card| card.fetch("number") }
      unless numbers.all? { |number| number.is_a?(Integer) && number.positive? } && numbers.uniq == numbers
        raise ArgumentError, "Numéros de cartes invalides ou dupliqués : #{catalogue}"
      end
      source_dir = Rails.root.join("app/assets/images/card_image", collection.fetch(:image_directory))
      directory = output.join(name.parameterize(locale: :en))
      FileUtils.mkdir_p(directory)

      cards.each do |card|
        number = card.fetch("number")
        filename = card["image_file"]
        if filename && !(filename.is_a?(String) && filename.match?(/\A[a-z0-9]+(?:-[a-z0-9]+)*\.jpg\z/))
          raise ArgumentError, "Fichier d’illustration invalide : #{filename}"
        end

        svg = renderer.render(
          name: card.fetch("name"), description: card.fetch("description"),
          rarity: card.fetch("rarity"), number: number, collection: name, total: cards.size,
          image_path: filename && source_dir.join(filename)
        )
        Tempfile.create(["card-", ".svg"], directory, encoding: "UTF-8") do |file|
          file.write(svg)
          file.close
          File.rename(file.path, directory.join(format("%03d.svg", number)))
        end
      end
      puts "#{name} — #{cards.size} cartes"
    end
    puts output
  end
end
