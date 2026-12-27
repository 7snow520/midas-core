# 变更记录

0.1.0 是 2026-07 的 Forage 课程版，我于 2026-11 在它基础上做了一轮工程加固。这里只记行为变化和关键取舍，实现细节看 commit。

格式遵循 [Keep a Changelog 1.1.0](https://keepachangelog.com/zh-CN/1.1.0/)，版本号遵循 [SemVer 2.0.0](https://semver.org/lang/zh-CN/)：`0.2.0` 是功能加固，进次版本号；`0.2.1` 只修缺陷、不加功能，进修订号。每个版本对应一个 annotated git tag 和一个 GitHub Release，点版本号可直接跳转；`pom.xml` 的 `<version>`、tag、打出的 jar 名三者一致。版本日期记该版改动定稿的日期，实际发布时刻见 Release 页面。

## [Unreleased]

尚未发版：本次只有工程配置与文档变化，没有业务行为变化，按本文件口径不进 0.3.0（0.3.0 留给功能加固），所以 `pom.xml` 的 `<version>` 仍是 0.2.1，最新 Release 仍是 v0.2.1。

> 版本边界（避免同一个版本号对应两份产物）：上文各版本的 0.2.1 指 tag `v0.2.1` 对应的产物；main 分支上 `pom.xml` 里同样写着 0.2.1，但已包含本段未发版改动，两者打出的 jar 内容不同。下次发版时统一升到一个新版本号（按改动性质取补丁版 0.2.2 或功能版 0.3.0），不会让同一个 0.2.1 长期对应两份不同的东西。

### Changed
- `pom.xml` 增加 `spring-boot-starter-actuator`；`application.yml` 的 `management` 段把 HTTP 暴露范围显式限定为 `health`、并设 `show-details: never`。默认值不是契约：将来新增端点不会被默认放出去（`env`/`beans`/`heapdump`），health 明细也不会带出数据库、磁盘等信息。
- `demo.cmd` 改 UTF-8（无 BOM）+ `chcp 65001`，中文不再乱码；`JAVA_HOME`/`KAFKA_HOME` 改为「先用环境变量、缺失才退回默认路径」，找不到 JDK 时明确报错退出而不是继续跑到一半失败。

### Added
- `启动说明.md`：本地启动顺序、每步验收判据、四个环境坑（字节码版本、wmic 缺失、push 被重置）与端口速查。
- Qodana 代码检查：`qodana.yaml` + `.github/workflows/qodana_code_quality.yml`（依赖仓库 secret `QODANA_TOKEN`，fork 后需自行配置）。

### Fixed
- README 两处会误导人的说法：JDK 兼容区间原写「Spring Boot 3.2.5 不支持 JDK 21+」，实际官方支持 17–21；Kafka 启动命令里的 `bitnami/kafka:3.7` 已从公共仓库迁出、无法拉取，改用官方 `apache/kafka:3.7.2`。
- `qodana.yaml` 的 `projectJDK` 由 `"24"` 改回 `"17"`，与 `pom.xml` 的 `java.version` 一致。

## [0.2.1] - 2026-11-18

第三轮自查。每条都是先在本机复现出来，再改。

这一版的代码改动同样由 AI 助手协助生成：自查列出的问题、修复方案和验证方式我逐条确认后才落地，最终在本机实跑 `mvn verify` 26 个测试。逐项依据写在 README 的「关于这个仓库」。

### Fixed
- 入账那一步命中 0 行没人管：扣款成功、入账落空，事务照样提交。现在直接抛异常、整笔回滚——宁可这笔报错，也不能让钱凭空消失。
- 重复投递的「被拒交易」会抛异常。查重原先排在业务校验之后，重投的非法消息在写 `FAILED` 流水时又撞唯一约束，被 Kafka 当成处理失败去重试。现在查重提到最前面，写失败流水这一步也接住重复。
- `txId` 超过 64 字符被截断成前 64 位，前 64 位相同的两笔不同交易会被判成同一笔、后到的那笔静默丢掉。改成存 SHA-256 指纹，并且超长号码直接拒绝。
- `/balance` 的 `userId` 传非数字时，返回的是 Spring 默认错误体，和其它 400 的格式对不上。补齐「类型转换失败」「缺必填参数」两类，统一成 ProblemDetail。

### Changed
- 异常捕获只认 `tx_id` 唯一约束，其它约束错误不再伪装成「重复交易」。原来按消息里有没有 `Unique` 字眼判断，精度这类错误也会被吞掉。
- `/balance` 查无此人原来只返回 404 空响应体，现在补上 ProblemDetail（detail 写明哪个 userId），和 400 用同一套错误格式。
- 激励金额超过 4 位小数按 0 处理（原来是悄悄四舍五入）。主链路对精度零容忍、激励侧容忍，等于同一套金额规则两种标准。
- 金额精度常量收敛到 `Money`，业务判定、实体映射、数据库列用同一个值。
- `/balance` 的 id 校验收敛：不再对「非正数」单开一条 400，能解析成数字但查不到（含 0、负数）统一 404——少一个特例，调用方少一种错误要处理。
- `docker compose` 拉起的应用改用 prod profile + PostgreSQL（原先 dev/H2，重启就是空库），加了 healthcheck 和 volume。
- `pom.xml` 的项目版本从 `0.0.1-SNAPSHOT` 改成 `0.2.1`。之前日志写着 0.2.1、打出来的 jar 却叫 `midas-0.0.1-SNAPSHOT.jar`，版本号跟摆设一样。现在日志、文档、产物三处对得上。

### Removed
- `testcontainers` 依赖。它唯一的用处是 `FileLoader` 借了内部 shaded 的 commons-io 读文件；改用 JDK 自带 API，顺手把这个重依赖删掉。

### 验证
26 个测试（21 业务/接口 + 3 端到端 + 2 并发）在 H2 和真实 PostgreSQL 14 上全绿，Kafka 用 `@EmbeddedKafka` 起的真 broker。另外把打好的 jar 单独起在 18082 / 18083 跑了一轮接口：`/balance` 的 200、404（带 ProblemDetail 体，`userId=0` 同）、400（非数字 / 缺参数）行为均符合预期。改完版本号重新打包，产物是 `target/midas-0.2.1.jar`，单独起在 18083 复测了 404 / 400 两个分支。课程验证器用 `-Pforage-verifier` 分关跑过：`TaskOne` / `TaskThree` / `TaskFive` 通过，`TaskTwo` / `TaskFour` 是课程设计的死循环（要求人工挂调试器看），这两关起来后消息都正常消费。版本收口：`v0.2.0`（提交 `70aa737`）与 `v0.2.1`（提交 `0e0799b`）已分别打 annotated tag 并发布 GitHub Release，`Latest` 指向 `v0.2.1`，`pom.xml`、tag、jar 名三处对齐。这轮仍没做的：多分区并行消费、长时间压测、Docker 镜像构建。

## [0.2.0] - 2026-11-16

这一版的代码改动由 AI 助手协助生成：改什么、不改什么、怎么验证由我决定，逐项依据写在 README 的「关于这个仓库」。

### Changed
- 金额全部换成 `BigDecimal`，库里 `NUMERIC(19,4)`。`float` 的尾差在对账时是灾难，`0.1 + 0.1` 都能算歪。
- 扣款改成一条带条件的 `UPDATE`（`where balance >= amount`），不再是「读余额 → 判断 → 写回」。并发下原本两笔交易能同时通过校验，账户直接透支。
- `/balance` 查不到用户返回 404。原来返回余额 0，调用方分不清「查无此人」和「余额就是零」。
- 金额超过 4 位小数直接拒绝，不做四舍五入。悄悄改金额比报错更危险。
- 激励服务的 HTTP 调用挪到事务外面。原先夹在扣款和入账中间，会把行锁和数据库连接占满整个 RPC 时长，下游一抖动消费就停摆。

### Added
- `txId` 去重，表上再加唯一约束。Kafka 是至少一次投递，重复消费必须防。
- 被拒的交易也落一条 `FAILED` 流水并记下原因。对账时「没有记录」比「记错了」更难查。
- Kafka 反序列化换成 `ErrorHandlingDeserializer` + 默认类型。原来外部发裸 JSON 会抛 `SerializationException`，错误处理器接不住，一条消息就能把分区堵死。

### Fixed
- 打包后的 jar 里根本没有 `application.yml`：配置一直躺在仓库根目录，不在 classpath，只有从仓库根目录启动才生效，进容器就丢配置。
- 金额列原本是浮点类型，改成 `NUMERIC(19,4)`。顺手清掉了 yml 的重复 key 和 pom 里没用上的 properties。

### Removed
- `DatabaseConduit`。一个只做转发的中间层，逻辑收敛进 `TransactionService`。

### 验证
当时 14 个测试（9 业务 + 3 端到端 + 2 并发）在 H2 和真实 PostgreSQL 14 上都跑过；`/balance` 的 200 / 404 / 400 用 curl 实测。没做的也记一笔：Docker 镜像没构建、多分区没测、没做长时间压测。

## [0.1.0] - 2026-07-15

Forage 课程版，收尾于提交 `e2e0b64`；tag 与 Release 为后续补齐。

- Kafka 消费交易消息 → 三道校验 → 调用激励 API → 更新余额 → `/balance` 查询
- 5 个 `Task*Tests`（打印日志人工核对，没有断言）

[Unreleased]: https://github.com/7snow520/midas-core/compare/v0.2.1...main
[0.2.1]: https://github.com/7snow520/midas-core/releases/tag/v0.2.1
[0.2.0]: https://github.com/7snow520/midas-core/releases/tag/v0.2.0
[0.1.0]: https://github.com/7snow520/midas-core/releases/tag/v0.1.0
