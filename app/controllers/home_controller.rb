# The landing page: the wall of faces, a search box and the way in to the World Cups.
class HomeController < ApplicationController
  def show
    @wall = Wall.current
    @first_year, @last_year, @tournaments =
      Tournament.kept.pick(Arel.sql("MIN(year)"), Arel.sql("MAX(year)"), Arel.sql("COUNT(*)"))
    @matches = Match.kept.count
    @goals = Goal.kept.count
  end
end
