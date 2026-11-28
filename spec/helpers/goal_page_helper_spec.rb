require "rails_helper"

RSpec.describe GoalPageHelper, type: :helper do
  let(:argentina) { create(:team, name: "Argentina") }
  let(:france) { create(:team, name: "France") }
  let(:final) do
    create(:match, stage: :final, home_team: argentina, away_team: france, home_score: 3, away_score: 3, date: Date.new(2022, 12, 18))
  end

  def score(minute, home, away, team)
    create(:goal, match: final, minute:, period: minute > 90 ? :extra_time_first : :first_half,
                  score_after_goal_home: home, score_after_goal_away: away, scoring_team: team)
  end

  describe "#goal_did_said" do
    it "follows the score of the 2022 final from each side" do
      goals = [score(23, 1, 0, argentina), score(36, 2, 0, argentina), score(80, 2, 1, france), score(81, 2, 2, france),
               score(108, 3, 2, argentina), score(118, 3, 3, france)]

      expect(goals.map { helper.goal_did_said(it, goals) }).to eq(
        ["Opened the scoring.", "Doubled Argentina’s lead.", "Pulled one back for France: 2–1.", "Levelled the final at 2–2.",
         "Put Argentina back in front, 3–2.", "Levelled the final again, at 3–3."]
      )
    end

    it "stretches a lead past two" do
      goals = [score(10, 1, 0, argentina), score(20, 2, 0, argentina), score(30, 3, 0, argentina)]

      expect(helper.goal_did_said(goals.last, goals)).to eq("Stretched Argentina’s lead to three.")
    end
  end

  describe "#stage_in_sentence" do
    it "lowers a stage's first letter, never a group's" do
      final.update!(stage: :round_of_16)
      expect(helper.stage_in_sentence(final)).to eq("round of 16")
      final.update!(stage: :group_stage, group_letter: "F")
      expect(helper.stage_in_sentence(final)).to eq("Group F")
    end
  end
end
