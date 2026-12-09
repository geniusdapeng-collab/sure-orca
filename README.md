# Sure ORCA

Sure ORCA 是可自托管的个人财务工作台，支持手动建账、交易导入、预算和家庭共享。首次启动从空库开始。完成实例注册后，才建立第一个真实家庭和管理员，之后按需录入或导入数据。

本项目基于 [Sure](https://github.com/we-promise/sure)。Sure 继承自 [Maybe Finance](https://github.com/maybe-finance/maybe)。Sure ORCA 由本仓独立维护，与 Maybe Finance Inc. 无隶属关系，也未获其背书。源基线与行为变更见 [ORCA 改造方案](docs/ORCA.md)。

## 自托管

安装 [Docker Compose](https://docs.docker.com/compose/install/)，从 GitHub 克隆本仓。新实例使用独立的应用密钥、数据库口令、卷和端口。

```sh
git clone https://github.com/geniusdapeng-collab/sure-orca.git
cd sure-orca
```

在本地 `.env` 中设置 `SECRET_KEY_BASE` 和 `POSTGRES_PASSWORD`，分别使用 `openssl rand -hex 64` 与 `openssl rand -hex 32` 生成。以现有实例升级时沿用原实例的加密配置。然后从本仓源码构建并启动。

```sh
docker compose -f compose.example.yml up --build -d
```

打开 `http://127.0.0.1:4670` 创建第一位管理员。用 `PORT` 可修改宿主机端口。默认只在环回地址监听。启用 AI、银行同步或备份服务之前先完成对应的实例配置。 [Compose 示例](compose.example.yml) · [上游备份和部署参考](docs/hosting/docker.md)

## 本地开发与测试

Ruby 版本由 [`.ruby-version`](.ruby-version) 固定。准备独立的 PostgreSQL（含 `pgcrypto`）和 Redis，默认本机端口分别为 `6230` 和 `6388`。在本地 `.env.local` 设置独立的数据库认证，并启用 `SELF_HOSTED=true`。参考 [本地配置示例](.env.local.example)。

```sh
bundle config set --local frozen true
bundle install
npm ci
npm run tokens:build
bin/rails db:prepare
bin/dev
```

测试用库默认 `sure_orca_test`。正常启动和数据库准备只写入运行所需的移动 OAuth 配置。历史回归夹具只允许在 `RAILS_ENV=test` 的环回 ORCA 测试库显式加载，不用于日常启动。 [开发与测试指南](docs/llm-guides/development.md)

## 客户端

桌面与移动源码的应用标识、回调协议均为 Sure ORCA 独立标识。移动端首启先填写你自己的服务器地址，注册与登录都使用该地址。浏览器可以直接访问实例。 [客户端参考](docs/clients.md)

## 许可证

本仓按 [GNU AGPLv3](LICENSE) 分发，并保留上游署名。原项目名称与商标归其权利人所有。对本仓的修改公布于 [Sure ORCA 源码仓](https://github.com/geniusdapeng-collab/sure-orca)。
