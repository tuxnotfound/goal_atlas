class RecordsController < ApplicationController
  def index
    @page = Records::BuildPageService.new.tap(&:call)
  end
end
