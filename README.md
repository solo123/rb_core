# 部署说明

## 环境必备：
- Ruby
- mongodb
- JDK
- Docker

## 第一次部署

采用 Docker Swarm 集群部署方式，包含 Portainer（Docker可视化管理）, Prometheus（服务器、Docker运行状态等数据收集）, Grafana（监控数据图表）, Traefik（Web 服务、证书管理及负载均衡）。

### 修改配置文件

根据部署的域名，修改 `config/my_env.rb` 中的配置。

### 配置 Mongo 数据库：

启动前，需要复制 `config/mongoid.sample.yml` 至应用启动目录中的 `config/mongoid.yml`，并修改数据库链接 `uri` 参数。

默认会创建管理员用户，但仍需要为数据库创建可读写的用户：
```
mongo mongodb://username:password@mongo:27017/dbname

# 进入 mongo 客户端，为数据库创建用户
use dbname
db.createUser({
    user: 'username',
    pwd: 'password',
    roles: [ { role: "readWrite", db: "dbname" } ]
})
```

### 初始化数据

在 irb 中创建创建默认权限组及超级管理员
```
require './change_parent.rb'
AutoIncId.find('Ns::Role').update(next: 0)
Role::Basic.destroy_all
# 核心企业-分销易
privs = [111, 112, 113, 114, 115, 116, 121, 122, 131, 132, 141, 142, 143, 144, 145, 146, 151, 152, 153, 154, 161, 162, 163, 164, 171, 172, 173, 174, 191]
Role::Basic.create(name: '核心企业-分销易', part: 1, use_for: 1, sort: 1, have_privs: privs)
# 业务员
privs = [111, 112, 113, 114, 115, 116, 121, 122, 131, 132, 141, 143, 144, 145, 151, 152, 153, 154, 161, 162, 163, 164]
Role::Basic.create(name: '业务员', part: 2, use_for: 2, sort: 11, have_privs: privs)
# 供应商
privs = [121, 131, 141, 144, 147]
Role::Basic.create(name: '供应商', part: 3, use_for: 2, sort: 12, have_privs: privs)
# 代理商
privs = [111, 112, 113, 114, 115, 121, 122, 131, 132, 141, 143, 144, 145, 151, 152, 153, 154, 161, 162, 163, 164, 181]
Role::Basic.create(name: '代理商', part: 4, use_for: 2, sort: 13, have_privs: privs)
# 经销商
privs = [121, 131, 141, 143, 144, 151, 152, 153, 154, 181]
Role::Basic.create(name: '经销商', part: 5, use_for: 2, sort: 14, have_privs: privs)
# 普尔翰达
privs = [111, 112, 113, 114, 115, 116, 121, 122, 131, 132, 141, 142, 143, 144, 145, 146, 147, 148, 151, 152, 153, 154, 161, 162, 163, 164, 171, 172, 173, 174, 181, 191, 511, 512, 513, 521, 522]
Role::Basic.create(name: '普尔瀚达', part: 6, use_for: 3, sort: 1, have_privs: privs)
# 合作伙伴
privs = [111, 112, 113, 114, 122, 132, 141, 144, 145, 151, 152, 153, 154]
Role::Basic.create(name: '合作伙伴', part: 7, use_for: 4, sort: 1, have_privs: privs)
# 普通商户
privs = [121, 131, 151, 152, 153, 154, 181, 191]
Role::Basic.create(name: '普通商户', part: 8, use_for: 5, sort: 1, have_privs: privs)
# 集团商户
privs = [111, 121, 122, 131, 132, 141, 144, 145, 148, 151, 152, 153, 154]
Role::Basic.create(name: '集团商户', part: 9, use_for: 6, sort: 1, have_privs: privs)
# 核心企业-分账易
privs = [111, 112, 113, 114, 115, 121, 122, 131, 132, 141, 142, 143, 144, 145, 146, 147, 151, 152, 153, 154, 161, 162, 163, 164, 171, 172, 173, 191]
Role::Basic.create(name: '核心企业-分账易', part: 1, use_for: 1, sort: 2, have_privs: privs)

u = User::PooulSuperUser.new(user_name: "abc", password: "123").save(validate: false)
```

通过 Postman 等工具确认登录接口可用，即可在登录后（带上`Authorization`头）用这个用户创建一个普尔类型的商户
```
POST /cms/merchants

{
    "merchant_type":0,
    "license_type":1,
    "role_id": 6,
    "business":{
        "short_name":"顶级商户"
    }
}
```

最后，需要将数据库中 `err_msgs` 表的 `_id: "success"` 这条数据的 `code` 改为 0。

### 修改 cron 命令

cron 的脚本内容中有 curl 直接请求接口触发的动作，需要根据实际域名，调整 cron 的内容。

### 创建目录结构

在容器或者对应服务器上执行 `linux/init-server.sh`，创建账单和证书存放的各类目录。

## 更新测试服务版本

1. 在`private`制品库中获取指定镜像名称及版本号，例如`pooul-backend:da893abc3604e6d5b32f7c46e1f5b88f06fccd93`；
2. 在 Portainer 中找到对应 Service 并进入，例如`pooul-staging_api`；
3. 找到 Continaer Image（容器镜像），在 Registry 选择`普尔瀚达@Coding`，输入完整镜像名称和版本号，`Apply Changes` 即可。

