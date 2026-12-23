require "base64"
require "json"
require "nokogiri"

class CardSvgRenderer
  BOX_ATTRIBUTES = %w[x y width height].freeze
  RARITIES = {
    "legend" => ["#eec266", "#684019", "#ffe7a1"],
    "epic"   => ["#c398f6", "#52267e", "#e8c8ff"],
    "rare"   => ["#72c5ff", "#214b80", "#bbecff"],
    "common" => ["#9be3a9", "#285e48", "#d0fad9"]
  }.freeze

  def initialize(template_dir: Rails.root.join("app/assets/images/template"))
    @template = Nokogiri::XML(template_dir.join("XLegend-template-zoning-v2.svg").read) do |config|
      config.strict.nonet
    end
    @zoning = JSON.parse(template_dir.join("XLegend-zones-v2.json").read)
  end

  def render(name:, description:, rarity:, number:, collection:, total:, image_path: nil)
    doc = @template.dup
    svg = doc.root
    svg["viewBox"] = @zoning.fetch("viewBox").join(" ")
    nodes = doc.xpath("//*[@id]").index_by { |node| node["id"] }
    zones = @zoning.fetch("zones")
    zones.each do |id, zone|
      clip = nodes.fetch("#{id}Clip").element_children.first
      apply_box(clip, zone)
    end
    nodes.fetch("ZoningGuides").remove
    nodes.fetch("ZoningMetadata").remove

    fill_image(nodes.fetch("CharacterImage"), zones.fetch("CharacterImage"), image_path)
    light = apply_rarity(nodes, rarity)
    label = nodes.fetch("DescriptionLabel")
    label.add_next_sibling(element(label, "text", {
      "x" => zones.fetch("DescriptionText").values_at("x", "width").sum,
      "y" => label["y"], "text-anchor" => "end", "font-family" => "monospace",
      "font-size" => label["font-size"], "font-weight" => "bold", "fill" => light
    }, rarity.upcase))

    heading = nodes.fetch("CharacterName")
    name_zone = zones.fetch("CharacterName")
    fit_text(heading, name_zone, name, size: 9.25)
    heading["y"] = (name_zone.fetch("y") + name_zone.fetch("height") * 0.72).to_s
    fill_description(nodes.fetch("DescriptionText"), zones.fetch("DescriptionText"), description)
    fit_text(nodes.fetch("CollectionName"), zones.fetch("CollectionName"), collection.upcase, size: 5.15)
    fit_text(nodes.fetch("CardNumber"), zones.fetch("CardNumber"), number.to_s.rjust(3, "0"), size: 5.25)
    fit_text(nodes.fetch("TotalCards"), zones.fetch("TotalCards"), total.to_s.rjust(3, "0"), size: 5.25)
    doc.to_xml
  end

  private

  def apply_box(node, zone)
    BOX_ATTRIBUTES.each { |attribute| node[attribute] = zone.fetch(attribute).to_s }
  end

  def fill_image(node, zone, path)
    return node.remove unless path

    apply_box(node, zone)

    payload = Base64.strict_encode64(File.binread(path))
    href = "data:image/jpeg;base64,#{payload}"
    node["href"] = href
    node["xlink:href"] = href
  end

  def apply_rarity(nodes, rarity)
    color, dark, light = RARITIES.fetch(rarity)
    gradient = nodes.fetch("RarityGradient")
    gradient.children.remove
    [[0, light], [20, color], [58, dark], [100, color]].each do |offset, tone|
      gradient.add_child(element(gradient, "stop", "offset" => "#{offset}%", "stop-color" => tone))
    end
    nodes.each do |id, node|
      next unless id.start_with?("RarityAccent")

      node["stroke"] = color if node["stroke"] == "#ffffff"
      node["fill"] = light if node["fill"] == "#ffffff"
    end
    light
  end

  def fit_text(node, zone, text, size:)
    x, width = zone.values_at("x", "width")
    node["x"] = (node["text-anchor"] == "end" ? x + width : x).to_s
    node["font-size"] = [size, width / [text_width(text, node["font-family"]), 1].max].min.to_s
    node["font-weight"] = "bold"
    node.content = text
  end

  def fill_description(node, zone, description)
    x, y, width, height = zone.values_at("x", "y", "width", "height")
    size = 5.55
    loop do
      lines = wrap_lines(description.to_s, width / size)
      if lines.size * size * 1.35 <= height
        node["x"] = x.to_s
        node["y"] = (y + size).to_s
        node["font-size"] = size.to_s
        node["fill"] = "#e2e3e8"
        node.children.remove
        lines.each_with_index do |line, index|
          node.add_child(element(node, "tspan", { "x" => x, "dy" => index.zero? ? 0 : size * 1.35 }, line))
        end
        break
      end
      size *= 0.9
    end
  end

  def wrap_lines(text, capacity)
    text.split.each_with_object([]) do |word, lines|
      combined = [lines.last, word].compact.join(" ")
      if lines.any? && text_width(combined, "sans-serif") <= capacity
        lines[-1] = combined
      elsif text_width(word, "sans-serif") <= capacity
        lines << word
      else
        # Les mots plus larges que la zone sont coupés à la limite d'un graphème.
        chunks = word.grapheme_clusters.each_with_object([""]) do |character, parts|
          parts << "" if text_width(parts.last + character, "sans-serif") > capacity
          parts.last << character
        end
        lines.concat(chunks)
      end
    end
  end

  def text_width(text, family)
    return text.length * 0.62 if family == "monospace"

    text.each_char.sum do |character|
      case character
      when /[MW@&]/ then 0.95
      when /[iIljt .,':’!]/ then 0.34
      when /[[:upper:]]/ then 0.74
      else 0.62
      end
    end
  end

  def element(parent, name, attributes, content = nil)
    Nokogiri::XML::Node.new(name, parent.document).tap do |node|
      node.namespace = parent.namespace
      attributes.each { |key, value| node[key] = value.to_s }
      node.content = content if content
    end
  end
end
