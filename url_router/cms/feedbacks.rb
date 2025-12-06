#frozen_string_literal: true

module Ns
  class Url_Cms_Feedbacks < AppBase

    before do
      login_required!
    end

    QuestionType = {
      1 => Question::Loan
    }

    post '/questions' do
      k = QuestionType[@t.delete(:question_type)]
      k.create!(@t)
      halt_ok
    end

    put '/questions/:qid' do |qid|
      Question.find(qid).update(@t)
      halt_ok
    end

    get '/questions' do
      k = QuestionType[params[:question_type].to_i]
      halt_ok data: k.where(version: params[:version]).asc(:updated_at).all
    end

    delete '/questions/:qid' do |qid|
      Question.find(qid).destroy
      halt_ok
    end

    FeedbackType = {
      1 => Feedback::Loan,
      2 => Feedback::Suggest
    }

    post '/?' do
      k = FeedbackType[@t.delete(:feedback_type)]
      k.create!(@t.merge(user_id: curr_uid, merchant_id: curr_mid))
      halt_ok
    end

    get '/?' do
      qdoc = params.slice(:_type, :user_id, :merchant_id, :created_at)
      halt_ok data: page(Feedback.where(qdoc).desc(:id))
    end

    get '/:fid' do |fid|
      halt_ok data: Feedback.find(fid)
    end

  end
end
