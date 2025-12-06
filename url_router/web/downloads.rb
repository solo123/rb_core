# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Downloads < AppBase
    include NginxHelpers

    # export_job的download_token不会下载后就删除，会一直保留，但文件有定时任务会清除，所以先校验一下文件是否存在，再下载
    get '/check' do
      d = DownloadToken.where(id: params[:download_token]).first
      halt_err :download_fail if d.nil?
      halt_err :file_not_exist unless File.exists?(PooulDailyBillSummary::ZIP_DIR + d.file_name)
      halt_ok
    end

    #??download_token=%s
    get '/download_by_date' do
      d = DownloadToken.where(id: params[:download_token]).first
      halt_err(:download_fail) if d.nil?
      d.delete if d.try(:export_job_id).blank? # 如果是导出的链接，那么不能删除，允许多次下载
      # ExportJob.find(d.try(:export_job_id)).update(is_download: true) if d.try(:export_job_id).present?
      halt_err :file_not_exist unless File.exists?(PooulDailyBillSummary::ZIP_DIR + d.file_name)
      send_file('/js/websites/data/zip_bill_downloads/' + d.file_name, :filename => d.file_name.split('/').last, :type => "application/octet-stream")
      # x_sendfile(d.file_name)
    end
  end
end
