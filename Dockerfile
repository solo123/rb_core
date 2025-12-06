FROM pooul-docker.pkg.coding.net/pooul/private/ruby-java:1.0

ARG APP_PATH='/app'
ENV PORT 7800
ENV RUBYOPT "-U -Ku -E utf-8:utf-8"

# 修改时区为上海+8时区
RUN mv /etc/localtime /etc/localtime.bak && ln -s /usr/share/zoneinfo/Asia/Shanghai /etc/localtime && echo 'Asia/Shanghai' > /etc/timezone

WORKDIR $APP_PATH
RUN gem sources --add https://gems.ruby-china.com/ --remove https://rubygems.org/
RUN gem install bundler -v 1.16.2

COPY Gemfile* ./
RUN bundle install --jobs 20 --retry 5 --path vendor/bundle --without development test

COPY . ./

CMD ["bundle", "exec", "rainbows", "-p", $PORT]

# Metadata
LABEL org.label-schema.vendor="ivan@英选" \
      org.label-schema.url="http://staging.pooul.com" \
      org.label-schema.name="普尔瀚达后端 API 项目" \
      org.label-schema.description="普尔瀚达后端 API 项目" \
      org.label-schema.version="v1.0.0" \
      org.label-schema.docker.schema-version="1.0"