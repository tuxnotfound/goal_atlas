module Archive
  # How well a name answers a search, accents aside: 4 when it is the whole name, 3 when it starts
  # the name, 2 when it starts one of its words, 1 when it is inside it, 0 when it is not there.
  # Shared by the search page's service.
  module Fitting
    private

    def fold(text) = ActiveSupport::Inflector.transliterate(text.to_s).downcase

    def fit(name, query)
      name = fold(name)
      return 4 if name == query
      return 3 if name.start_with?(query)
      return 2 if " #{name}".include?(" #{query}")

      name.include?(query) ? 1 : 0
    end

    # A team also answers to its three-letter code, and a search of several words may name several.
    def team_fit(team, query)
      words = query.split.select { it.length >= 3 }
      by_word = words.size > 1 && words.any? { fit(team.name, it) >= 2 } ? 2 : 0
      [fit(team.name, query), (4 if fold(team.fifa_code) == query).to_i, by_word].max
    end

    # A player answers best to a whole word of his name: "Müller" finds Gerd and Thomas as surely as
    # the Brazilian who went by that one name.
    def player_fit(name, query)
      " #{fold(name)} ".include?(" #{query} ") ? 4 : fit(name, query)
    end

    # A World Cup answers to its year, and to a country that hosted it.
    def cup_fit(cup, query)
      return 4 if cup.year.to_s == query
      return 2 if query.length >= 3 && cup.host_countries.any? { fit(it, query) >= 2 }

      fit("world cup #{cup.year}", query) >= 3 ? 1 : 0
    end

    # A stadium answers to its name and to its city.
    def ground_fit(ground, query)
      [fit(ground.name, query), (2 if fit(ground.city, query) >= 2).to_i].max
    end
  end
end
