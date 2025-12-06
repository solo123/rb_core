module Ns # Author: Jason.liu Contact: jminfo@126.com
  class UrlDemo < AppBase
    apost '/abp' do
      halt_ok upload: get_body_json!, aparams: aparams
    end

    # FILE_UPLOAD_DIR = settings.root + '/uploads/'
    def fname_hash(id)
      t = id.to_s
      settings.root + '/uploads/' + t.last(2) + '/' + t
    end

    # 商户上传somethings
    # params: {
    #   "file"=>{
    #     :type=>"image/png",
    #     :head=>"Content-Disposition: form-data; name=\"file\"; filename=\"bb2.png\"\r\nContent-Type: image/png\r\n",
    #     :tempfile=>'#',
    #     :name=>"file",
    #     :filename=>"bb2.png"
    #   }
    # curl http://example.com/image -F my_file=@"/run/shm/image.jpg" -F "name=new_name"
    apost '/upload' do
      Array.wrap(aparams[:files]).each do |t|
        if t && (tmpfile = t[:tempfile]) && (fname = t[:filename])
          FileUtils.mv(tmpfile, 'uploads/' + fname)
          # File.open('uploads/' + fname, "w") do |f|
          #   # f.write tmpfile.read
          #   f.write(chunk) while chunk = tmpfile.read(64.kilobytes)
          # end
        end
      end

      http = EM::HttpRequest.new('http://qiniu.com/').post :file => 'largefile.txt'
      http.callback { |chunk| puts "Upload finished!" }
    end

    # some weird ajax upadload
    # if file is a string, we are using XHR upload, else use regular upload
    apost '/ajax_upload' do
      # fname = aparams[:file]
      # xhr.setRequestHeader('X-Filename', file.fileName);
      fname = env['HTTP_X_FILENAME']
      File.open('uploads/' + fname, "w") do |f|
        f.write(chunk) while chunk = request.body.read(64.kilobytes)
      end
    end
  end
end
