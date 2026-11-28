# Fjelstul World Cup Database

The five CSV files in this folder are unmodified copies of files from the Fjelstul World Cup
Database, v.1.2.0 (https://www.github.com/jfjelstul/worldcup): `award_winners.csv`, `goals.csv`,
`matches.csv`, `penalty_kicks.csv` and `players.csv`. They were added here on 2026-05-20 and
still matched the database's `master` branch byte for byte on 2026-11-28.

© 2023 Joshua C. Fjelstul, Ph.D.

The files are licensed under the Creative Commons Attribution-ShareAlike 4.0 International
licence (https://creativecommons.org/licenses/by-sa/4.0/legalcode). No other terms of this
repository apply to them. The database comes as-is and with no warranties of any kind: see the
disclaimer in its README.

`db/seeds/import.rb` reads these files into The Goal Atlas's own database for 1930 to 2022.
There the data is changed: cleaned, cross-checked against other sources and added to. The site
credits the database on its About page and shares its own version of that data under the same
licence.

To cite the database:

> Fjelstul, Joshua C. "The Fjelstul World Cup Database v.1.2.0." July 19, 2023. https://www.github.com/jfjelstul/worldcup.
