FROM ruby:2.5.1
RUN echo \
      deb http://mirrors.tuna.tsinghua.edu.cn/debian/ stretch main contrib non-free\
      deb-src http://mirrors.tuna.tsinghua.edu.cn/debian/ stretch main contrib non-free\
      deb http://mirrors.tuna.tsinghua.edu.cn/debian/ stretch-updates main contrib non-free\
      deb-src http://mirrors.tuna.tsinghua.edu.cn/debian/ stretch-updates main contrib non-free\
      deb http://mirrors.tuna.tsinghua.edu.cn/debian/ stretch-backports main contrib non-free\
      deb-src http://mirrors.tuna.tsinghua.edu.cn/debian/ stretch-backports main contrib non-free\
      deb http://mirrors.tuna.tsinghua.edu.cn/debian-security stretch/updates main contrib non-free\
      deb-src http://mirrors.tuna.tsinghua.edu.cn/debian-security stretch/updates main contrib non-free\
    > /etc/apt/sources.list
RUN apt-get update
RUN apt-get install -y default-jdk cron
ENV JAVA_HOME '/usr/lib/jvm/java-8-openjdk-amd64'
RUN javac -version