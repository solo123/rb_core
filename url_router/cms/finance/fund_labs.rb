module Ns
  class Url_Cms_Finance_FundLabs < AppBase

    before do
      pooul_user_only!
    end

    post '/?' do
      halt_ok data: FundLab.create!(@t)
    end

    put '/:_id' do |_id|
      FundLab.find(_id).update! @t.to_mg_dot
      halt_ok
    end

    delete '/:_id' do |_id|
      FundLab.find(_id).destroy
      halt_ok
    end

  end
end
