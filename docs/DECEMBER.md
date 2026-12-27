# MoonUnleash 0.2.0 十二月验收

MoonUnleash 将 Unleash 的功能评估移植到 MoonBit，在本地完成判定。按主办方十二月验收通知，初审通过后无需另交表格。验收以 **2026 年 12 月 31 日 23:59** 的 GitHub 仓库快照为准，安排在 2027 年 1 月第一周。以下为项目自查和复现说明。 另见[大赛章程第 5.1 节](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd#doxcnhJF38hpDWBd4wNdweX6J5b)。

最低要求为 `moonc 1.0.0-rc3`。运行 `moon version --all` 查看编译器，或用 [版本检查](../tools/check-moonc.mjs)执行 `node tools/check-moonc.mjs`。CI 在任务通知中保留实际编译器版本和提交 SHA。

## 参赛与贡献归属

本项目由一人参赛。[bzf0654-coder](https://github.com/bzf0654-coder) 是参赛、仓库管理与 Mooncakes 发布账号，[fbzqqqq](https://github.com/fbzqqqq) 是同一参赛者用于 Git 提交的账号。两者属于同一人，提交历史保留原作者记录。上游规范及移植参考另列在[来源和许可](../THIRD_PARTY.md)。旧清单中的身份待确认项于 2026-12-27 确认。

## 本月新增贡献

十二月重新申报使用同一仓库。申报时的基线为 [114abd5](https://github.com/bzf0654-coder/moonunleash-/tree/114abd536f90a14705985a089c3d2d326797f63c)，对应此前公开的 0.1.0。该版本已有策略、依赖、轮询和布尔批量评估。上游 294 项固定规范及既有真实服务覆盖均沿用原有口径。[基线以来的完整变更](https://github.com/bzf0654-coder/moonunleash-/compare/114abd536f90a14705985a089c3d2d326797f63c...main)

新接口解决了布尔批量和独立变体请求之间的分流不一致问题。一个子开关要求父项分配到特定变体时，先查询子项再查询父项，旧的两次独立调用可能消费不同的随机数。现在用一次 `resolve_many` 读取同一代次的决定、原因、变体和 payload。首次求值同时确定策略和变体，后续父依赖和同名请求复用该次决定。请求结束即释放缓存。未增加跨用户的状态。

- [类型封装](https://github.com/bzf0654-coder/moonunleash-/commit/ac4a295)修复了新版工具链严格检查失败。下游负例要求读取私有快照字段时编译失败。
- [批量决策的实现和测试](https://github.com/bzf0654-coder/moonunleash-/commit/722040b)覆盖随机父项、相同请求重复项、tenant 上下文、过期、拒绝更新、回调重入和配置切换。在线路径逐项计数，内部父项不增加计数。真实服务验证新增子项优先的批次并原样保留数据库计数要求。
- 新版发布包隔离了服务控制脚本、测试资料及旧报告。独立下游项目核对包文件、实际运行两个文档用例，并检查在线类型和外部访问限制。
- [变更预检](PLAYGROUND.md)在同一组上下文中比较前后两份配置，区分开关、变体、下发内容和判定原因的变化。可在离线浏览器和 MoonBit 命令行复现。

## 安装包复核

[0.2.0 标签](https://github.com/bzf0654-coder/moonunleash-/tree/v0.2.0)指向 `08321482c0353b9b8cff188ba64180da09ddf92e`。Mooncakes 于北京时间 2026-12-27 10:14 发布 [bzf0654-coder/sdk@0.2.0](https://mooncakes.io/docs/bzf0654-coder/sdk)。在仓库的 main 分支使用 Node.js 24 和 MoonBit 执行以下两条命令。

```sh
moon view bzf0654-coder/sdk
node tools/consumer.mjs --registry
```

1. [安装验证](../tools/consumer.mjs)在独立应用内调用 `moon add bzf0654-coder/sdk@0.2.0`，逐字节核对 25 个文件。安装后直接从包内 README 提取 2 个用例。只复制测试数据、报告程序和演示到应用，所有 SDK 实现均由包管理器解析。该模式无需 Python。
2. [规范复核](../tools/downstream-spec.mjs)从上游原文件独立枚举期望值，检查 24 份摘要和 22 组规范。JS、Wasm 和 Wasm-GC 分别通过 294 个用例，三个后端也都通过业务演示和回滚。只改报告中的预期值与实际值、重复一条或删一条结果都被拒绝。线上客户端和私有字段访问由独立编译检查覆盖。
3. 省略 `--registry` 时，使用本机的 ZIP 做同样检查，需要 Python 3.10+。发布 ZIP 的 SHA-256 为 `6c5501ab1817038c882d0ec5a5452950ea41d2661c3bb753de58a98bc65ca64f`。首次重装遇到本机旧索引目录不可写，换用空的 `MOON_HOME` 后，默认 Git 索引和 API 模式都能安装。新版下游验证器从空缓存安装后与 ZIP 的三份用例结果摘要一致。
4. 发布提交的[四个后端 CI](https://github.com/bzf0654-coder/moonunleash-/actions/runs/52042606364)各通过 294 项，0 失败、0 跳过。[两项真实服务验收](https://github.com/bzf0654-coder/moonunleash-/actions/runs/52042606345)在 Wasm 和 Linux native 上分别通过 20 步操作。第 3 代配置中先查子项再查父项，得到 `gold` 和 `blue`。停服恢复前、后的 PostgreSQL 读回都与预期一致。也可核对[标签的 SDK 测试](https://github.com/bzf0654-coder/moonunleash-/actions/runs/52043151406)与[标签的真实服务测试](https://github.com/bzf0654-coder/moonunleash-/actions/runs/52043151454)。

以上发布记录指向固定提交。此后的主分支增加独立应用、测试与核验工具，已发布库文件保持不变。已知 Unicode 兼容差异仍见文末。

复查公开 CI 时，可以在当前 main 的源码目录中对同一提交的两条工作流分别执行以下命令。这里选用已运行过浏览器示例的提交，正式发布标签的工作流见上文。

```sh
node tools/ci-status.mjs 52051235551 d1661322150ebd29d5c71708a41cc0757d1d7571 sdk
node tools/ci-status.mjs 52051235529 d1661322150ebd29d5c71708a41cc0757d1d7571 real-server
```

曾观察到 GitHub 的通用任务列表仍将已完成的 native 任务列为运行中。[读取器](../tools/ci-status.mjs)先确认仓库、工作流和提交，再按具体运行轮次读取任务，逐项核对运行 ID、轮次和提交。只有当轮覆盖全部目标、步骤、有效附件和结果摘要时才认定证据齐全。若任务状态尚未同步，保留记录并稍后复查。产物过期后可查公开任务日志及已归档的摘要。离线负例可用 `node tools/ci-proof.test.mjs` 复现。

## 复现三个业务场景

```sh
git clone https://github.com/bzf0654-coder/moonunleash-.git
cd moonunleash-
moon update
moon run cmd/rollout --target wasm-gc
```

[结算灰度、模型变体和多租户预览](RESOLUTION.md)使用确定性上下文。程序先验证两个企业用户命中不同模型，同一用户换为免费套餐后预览关闭，再验证坏配置保留上一代、超过时限禁用、回滚到第二代。首次下载依赖需要网络，运行不需要真实令牌。

## 浏览器演示

[直接下载离线演示](https://raw.githubusercontent.com/bzf0654-coder/moonunleash-/main/docs/demo.zip)，解压后打开 `demo.html`，无需服务、令牌或网络。[从源码构建](PLAYGROUND.md)可在 `ci-output` 生成同一应用。

1. 默认的企业用户 user-2 命中 treatment。预览先读取父项，随后查询推荐实验仍得到 model-v2。切到免费版，再切回企业版，观察同一个用户的决定。
2. 查看 100 个固定 ID 各自的分流。100% 覆盖时 47 人命中 control、53 人命中 treatment。改变覆盖率，点击任意方格查看其实际返回。
3. 时间推进至 50 ms 时安装坏配置，100 ms 标记陈旧，500 ms 达到过期上限。511 ms 可见回滚后的第 2 代。每次选择都会从头构造快照，时间为演示输入。
4. 打开「变更预检」并保留灰度换组示例。确认 3 条上下文、6 条决定和 1 条内容变化。修改配置，切换到「坏配置」查看错误路径，再用有效请求保存报告。

独立的 [MoonBit 入口](../tools/playground/bridge.mbt)调用已安装包的 `SnapshotStore` 和 `resolve_many`。[构建脚本](../tools/playground/build.mjs)先逐文件比对发行包与仓库，再运行[编译后接口测试](../tools/playground/check.mjs)。UI 在本机绘制结果。JS 工作流将页面与 `browser-build.json` 放入 `verification-js`。工作流只测试计算入口和页面脚本语法，真实服务由另一条工作流检查。

## 逐项核对

| 要求 | 实现和复核方式 |
| --- | --- |
| MoonBit 主实现 | [核心判定](../sdk.mbt)、[依赖](../dependencies.mbt)、[变体](../variants.mbt)、[批量决策](../resolution.mbt)、[状态机](../store.mbt)、[在线客户端](../online/client.mbt)均为 MoonBit。Node 仅承担差分与验收控制 |
| 公开和连续开发 | [GitHub 仓库与提交历史](https://github.com/bzf0654-coder/moonunleash-/commits/main/)保留原始进度和失败修复记录。见[开发历程](DEVELOPMENT_STORY.md) |
| 功能与结构 | [兼容范围](COMPATIBILITY_SCOPE.md)、[delta](DELTA.md)、[计数](METRICS.md)和[批量一致性](RESOLUTION.md)分别定义支持范围 |
| 文档与复现 | [源码安装](../README.md)与[下游代码](../README.mbt.md)，在线示例见 [cmd/live](../cmd/live/main.mbt) |
| 持续集成 | [Ubuntu SDK 检查](../.github/workflows/ci.yml)覆盖四个后端的检查、构建、普通和优化测试、示例。[Windows 和 macOS](../.github/workflows/portable.yml) 另跑 Wasm-GC 检查、优化构建、测试和 README 示例。[双后端真实服务](../.github/workflows/real-server.yml)独立验证服务交互。以同一提交的各项任务为准 |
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

2026-12-27 在 Windows 使用 `moon 0.1.20261218` 和 `moonc v1.0.0-rc3+59b6157b9` 核验。主仓库的 Wasm 测试共 115 项，Wasm-GC 和 JS 各 99 项。Wasm 另含在线传输测试。独立应用的 11 项测试覆盖父子共享分流、仅内容变化、固定时间、输入上限、过期与恢复，单独运行，不计入上述数字。

固定规范每后端检查 24 项摘要、22 组和 294 项断言。HTTP 故障演练使用受控服务。另一路 Linux CI 启动固定 Unleash OSS 7.4.0 与 PostgreSQL，通过真实 HTTP 检查注册、ETag/304、真实配置、停服恢复和两次数据库读回。各层结果分开核验。Linux native 的结果不能外推到 Windows native。

已知 [Unicode 分桶差异](UNICODE.md)仍保留。没有 SSE 传输、磁盘缓存或 OpenFeature 适配。业务鉴权和实验曝光归因由应用负责。
