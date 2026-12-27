# MoonUnleash 0.2.0 十二月验收

项目将 Unleash 服务端功能评估移植到 MoonBit。已有 Unleash 服务的团队可以直接在 MoonBit 中判定开关，无需把每次业务请求发回配置中心。以下按[大赛章程第 5.1 节](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd#doxcnhJF38hpDWBd4wNdweX6J5b)整理技术证据。主办方另行评审。

## 本月新增贡献

十二月重新申报使用同一仓库。申报时的基线为 [114abd5](https://github.com/bzf0654-coder/moonunleash-/tree/114abd536f90a14705985a089c3d2d326797f63c)，对应此前公开的 0.1.0。该版本已有策略、依赖、轮询和布尔批量评估。上游 294 项固定规范及既有真实服务覆盖均沿用原有口径。[基线以来的完整变更](https://github.com/bzf0654-coder/moonunleash-/compare/114abd536f90a14705985a089c3d2d326797f63c...main)

新接口解决了布尔批量和独立变体请求之间的分流不一致问题。一个子开关要求父项分配到特定变体时，先查询子项再查询父项，旧的两次独立调用可能消费不同的随机数。现在用一次 `resolve_many` 读取同一代次的决定、原因、变体和 payload。首次求值同时确定策略和变体，后续父依赖和同名请求复用该次决定。请求结束即释放缓存。未增加跨用户的状态。

- [类型封装](https://github.com/bzf0654-coder/moonunleash-/commit/ac4a295)修复了新版工具链严格检查失败。下游负例要求读取私有快照字段时编译失败。
- [批量决策的实现和测试](https://github.com/bzf0654-coder/moonunleash-/commit/722040b)覆盖随机父项、相同请求重复项、tenant 上下文、过期、拒绝更新、回调重入和配置切换。在线路径逐项计数，内部父项不增加计数。真实服务验证新增子项优先的批次并原样保留数据库计数要求。
- 新版发布包隔离了服务控制脚本、测试资料及旧报告。独立下游项目核对包文件、实际运行两个文档用例，并检查在线类型和外部访问限制。

## 复现三个业务场景

```sh
git clone https://github.com/bzf0654-coder/moonunleash-.git
cd moonunleash-
moon update
moon run cmd/rollout --target wasm-gc
```

[结算灰度、模型变体和多租户预览](RESOLUTION.md)使用确定性上下文。程序先验证两个企业用户命中不同模型，同一用户换为免费套餐后预览关闭，再验证坏配置保留上一代、超过时限禁用、回滚到第二代。首次下载依赖需要网络，运行不需要真实令牌。

## 逐项核对

| 要求 | 实现和复核方式 |
| --- | --- |
| MoonBit 主实现 | [核心判定](../sdk.mbt)、[依赖](../dependencies.mbt)、[变体](../variants.mbt)、[批量决策](../resolution.mbt)、[状态机](../store.mbt)、[在线客户端](../online/client.mbt)均为 MoonBit。Node 仅承担差分与验收控制 |
| 公开和连续开发 | [GitHub 仓库与提交历史](https://github.com/bzf0654-coder/moonunleash-/commits/main/)保留原始进度和失败修复记录。见[开发历程](DEVELOPMENT_STORY.md) |
| 功能与结构 | [兼容范围](COMPATIBILITY_SCOPE.md)、[delta](DELTA.md)、[计数](METRICS.md)和[批量一致性](RESOLUTION.md)分别定义支持范围 |
| 文档与复现 | [源码安装](../README.md)与[下游代码](../README.mbt.md)，在线示例见 [cmd/live](../cmd/live/main.mbt) |
| 持续集成 | [SDK 检查](https://github.com/bzf0654-coder/moonunleash-/actions/workflows/ci.yml)覆盖检查、release 构建、测试和示例。[双后端真实服务](https://github.com/bzf0654-coder/moonunleash-/actions/workflows/real-server.yml)独立验证服务交互。审阅时以同一提交 SHA 的各项任务为准 |
| 可运行示例 | [稳定分桶](../cmd/main/main.mbt)和[三场景演示](../cmd/rollout/main.mbt)都能直接运行 |
| 核心测试 | [批量](../resolution_test.mbt)、[计数](../online/metrics_test.mbt)、[状态](../store_test.mbt)、[官方规范](spec-inventory.json)和[真实服务](REAL_SERVER.md)覆盖不同层面 |
| Mooncakes | [bzf0654-coder/sdk](https://mooncakes.io/docs/bzf0654-coder/sdk)，使用 `moon view bzf0654-coder/sdk` 核对版本，`node tools/consumer.mjs --registry` 按 moon.mod 版本新建消费项目核验 |
| 开源许可 | [Apache-2.0](../LICENSE)、[NOTICE](../NOTICE)和[参考来源](../THIRD_PARTY.md)列明改编范围和依赖条款 |

## 本地与云端的分工

使用 MoonBit、Node.js 24 和 Python 3.10+。Python 只用于检查 ZIP。Windows 可把最后一条命令的 Python 参数指定为解释器完整路径。

```sh
moon fmt --check
moon check --target all --deny-warn
moon build --target wasm,wasm-gc,js --release --deny-warn
moon test --target wasm,wasm-gc,js --deny-warn
node tools/conformance.mjs wasm-gc
node tools/http-smoke.mjs
node tools/consumer.mjs
```

2026-12-27 在 Windows 从源码归档解包，以 `moon 0.1.20261218` 和 `moonc v1.0.0-rc3+59b6157b9` 核验。Wasm 通过 110 项测试，Wasm GC 和 JS 各通过 94 项。三个后端分别构建 release，运行两个离线程序，并从待发布 ZIP 在新项目中执行两个文档用例。Wasm 另含在线传输测试。验收时可用上面的命令在当前版本复核。

固定规范每后端检查 24 项摘要、22 组和 294 项断言。HTTP 故障演练使用受控服务。另一路 Linux CI 启动固定 Unleash OSS 7.4.0 与 PostgreSQL，通过真实 HTTP 检查注册、ETag/304、真实配置、停服恢复和两次数据库读回。各层结果分开核验。Linux native 的结果不能外推到 Windows native。

已知 [Unicode 分桶差异](UNICODE.md)仍保留。没有 SSE 传输、磁盘缓存或 OpenFeature 适配。业务鉴权和实验曝光归因由应用负责。
