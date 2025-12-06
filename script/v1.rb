Response::Alipay.ne(sign_ok: true).limit(5).pluck :resp_body, :sign_ok

Response::Alipay.each do |d|
  # puts d.id
  doc = d.resp_body.auto_parsed!

  unless doc[:sign]
    print '*'
    next
  end

  sg, _dc = AlipaySignTools.verify(doc.dup)
  print '.'
  next if sg
  ap doc
end


xml = Nokogiri::XML::Builder.new(:encoding => 'GB2312') do |xml|
  xml.CMBC(:header => '100', :version => '100', :security => 'none', :lang => 'chs', :trnCode => 'Xfer') {
    xml.requestHeader {
      xml.dtClient Time.now.strftime('%F %T')
    }
  }
end.to_xml
