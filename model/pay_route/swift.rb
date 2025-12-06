#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class Swift < self

      def post_content_type
        Hash.new(:xml)
      end

      def resp_content_type
        Hash.new(:xml)
      end

    end
  end
end
