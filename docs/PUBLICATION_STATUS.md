# 公开发布与云端验收

## 2026-12-27 · 0.2.0

[发布标签](https://github.com/bzf0654-coder/moonunleash-/tree/v0.2.0)与[Mooncakes 文档](https://mooncakes.io/docs/bzf0654-coder/sdk@0.2.0)已公开。[安装包复核](DECEMBER.md#安装包复核)包含本期发布、三后端安装验证和真实服务结果。单人参赛及[两个账号的贡献归属](DECEMBER.md#参赛与贡献归属)已确认。以下是过去版本的记录。

## 2026-12-04：已公开发行 `bzf0654-coder/sdk@0.1.0` 并从注册表独立验证

- 模块名经用户明确授权由 `moonunleash/sdk` 改为 **`bzf0654-coder/sdk`**：命名空间对齐已登录账号 `bzf0654-coder`，包段 `sdk` 不变，版本 `0.1.0`。GitHub 仓库名 `moonunleash-` 与上报 Unleash 的 SDK 标识串 `moonunleash:0.1.0` 是不同身份，保持不变。**已正式发行并从公共注册表独立安装验证**：`moon publish` 返回 `200 OK`，`moon view bzf0654-coder/sdk` 显示 latest `0.1.0`（发布于 2026-12-04T09:53Z）；独立消费者 `moon add bzf0654-coder/sdk@0.1.0` 从注册表下载（无本地覆盖），wasm/wasm-gc/JS 运行均通过 enabled/missing/fallback 与 32 层深度守卫断言，native 仅严格类型检查。这仍非 Unleash 官方认可或生产就绪认证，Windows native 运行时未测。
- 官方 `moon package --list` 和 `moon package` 已成功生成本地 ZIP；这不是正式发行。实际归档检查先发现默认省略 `.github` 目录造成三处文档断链；首份改包复验又发现 Unicode 说明指向未打包的 `.npmrc`。全量扫描确认该改包仅剩这一处断链，四处链接均已改为公开 GitHub 源码地址；保留首份改包的失败记录，不为保留链接而把开发配置装入发行包。
- 本轮初期未登录；收到登录完成反馈后，官方 `moon whoami` 实际输出 `Logged in as bzf0654-coder`。随后 `moon publish --dry-run` 的归档检查通过，但服务端明确返回 `403 Forbidden` / `User mismatch`：模块前缀 `moonunleash` 与认证用户 `bzf0654-coder` 不匹配。用户随后明确授权按账号改名，已将命名空间改为 `bzf0654-coder`（见上），从根源消除该不匹配；新名下 `moon publish --dry-run` 返回 `202 Accepted`、正式 `moon publish` 返回 `200 OK`，公共安装验证已完成（见上）。网站其他账号登录或生成新 Token 不能替代目标账号身份；凭据只留在本机，不在聊天、源码或证据中提交。
- 归档消费者使用本地解压的 SDK，只是离线验证，不是公共注册表安装证据。独立消费者已在 wasm、wasm-gc、JS 上以 `--jobs 1 --deny-warn` 编译运行成功，均检查已启用开关、缺失开关和显式 fallback 三项断言；native 仅严格类型检查通过，未运行 Windows native 可执行文件。这也不是在线传输或真实 Unleash 重验。首轮消费者遗漏 `fn main raise` 的脚本错误及随后 Windows“页面文件太小”的构建失败均保留，未改记为通过。
- 无本地 SDK 成员覆盖的独立注册表消费者已尝试 `moon add moonunleash/sdk@0.1.0`。首试因 Git 本机代理连接失败而无法同步索引，这个网络错误本身不证明缺包；后续仅对子进程禁用该失效代理，未改全局配置或关闭 TLS 校验，官方 CLI 成功更新索引后明确返回 `module moonunleash/sdk was not found in the registry`。因此仍未完成公共安装。完整发行验收须实际发布成功、官方版本可见，再由独立消费者从注册表下载、构建并运行。
- 改名提交 `7cc88c3` 同时修复了 rc1 的第二处弃用：`online/client.mbt` 的 `buffer.write_bytes` 改为 `write_bytesview`（两工具链均存在、行为一致）。其[四后端 SDK CI](<https://github.com/bzf0654-coder/moonunleash-/actions/runs/47310156394>)在 moonc `v1.0.0-rc1+3c0520448` 上各 **22 组 / 294 Pass / 0 Fail / 0 NotRun**、24 哈希通过；同 SHA [真服务 CI](<https://github.com/bzf0654-coder/moonunleash-/actions/runs/47310156435>) native/wasm 均 PASS。本地 wasm 102/102、wasm-gc 87/87、JS 87/87、native 严格检查通过。`moon publish` 无 `--jobs` 选项，其解压复验在本机固定 2 GiB 页面文件、提交限额近乎占满时默认并行会 OOM；仅以单核进程亲和强制 moon 串行（用后恢复），未改全局网络/页面文件/凭据。发行与注册表验证证据见 `MoonUnleash-验收证据/mooncakes-preflight-20261204-d8b4f43c/publication-success-bzf0654.json`。
- 跨工具链复核保留原始失败：[提交 `94d443a` 的 SDK CI](<https://github.com/bzf0654-coder/moonunleash-/actions/runs/47301353174>) 在 Moon `0.1.20261126` / moonc `v1.0.0-rc1+3c0520448` 上，四个后端均因两个 `max_nesting_depth` 参数弃用而未通过严格检查；同源码的 [Unleash 7.4.0 真服务 CI](<https://github.com/bzf0654-coder/moonunleash-/actions/runs/47301353122>) 虽 native/wasm 均成功，也不能替代 SDK 严格测试。新版标准库还将此参数改成 stack-safe 解析切换阈值，不再拒绝过深输入；SDK 现于解析前独立执行 Context 32 层、完整/增量配置 64 层预算（根容器为第 1 层，空容器也计数），并保留 `--deny-warn`。超深输入统一抛出 SDK 的 `ConfigError::Invalid`，而非依赖旧标准库的 `DepthLimitExceeded`；公开异常签名不变，但调用方不能继续依赖旧的具体错误分支。最终修复、归档和 CI 以各自精确源码及证据记录为准，不覆盖旧失败。

## 2026-11-20：固定范围技术验收通过

源码 **`1f5cc6378948d1ac04655c64871e24d6bfbab665`** 已普通提交推送，并同时通过[四后端 SDK CI](https://github.com/bzf0654-coder/moonunleash-/actions/runs/44690815957)与[双后端真服务验收](https://github.com/bzf0654-coder/moonunleash-/actions/runs/44690815719)。wasm、wasm-gc、JS、Linux native 各 **22 组 / 294 Pass / 0 Fail / 0 NotRun**，保留 24 项原始哈希；真服务 wasm/native 分别通过固定 v7.4.0 的注册、配置获取/ETag、策略变体/约束/依赖、同客户端故障恢复、两次 metrics 接收与精确数据库读回，以及申请书推荐示例的七项真实快照判定。公共 delta、完整约束/依赖、有界 metrics 和独立 UTF-8 裁定均在该版本内。

[SDK 证据](<../artifacts/ci-run-44690815957.json>)和[真服务证据](<../artifacts/ci-run-44690815719.json>)逐项验证同 SHA、必需 job/step、实际工具链、当前运行汇总、报告摘要及非空产物元数据；**未下载认证保护的原始产物归档**。实际云端工具链为 Moon `0.1.20261119 (738607b)` / moonc `v0.10.22+124d61d05`，数据库 PostgreSQL `15.20`。Windows native 仍仅类型检查，Mooncakes 未发布，非生产就绪或官方认证声明。文档收口后的最终提交仍须重新核验同 SHA 运行，不把本次证明改标为其他源码。此前 readiness/bootstrap/recovery 失败完整保留，见[验收台账](<ACCEPTANCE.md>)；下面 104/93 条结果均为当时的历史范围。

## GitHub 源码公开（不是 Mooncakes 发行）

用户给出的正确仓库是 [bzf0654-coder/moonunleash-](https://github.com/bzf0654-coder/moonunleash-)（名称末尾有连字符）。公开 API 先确认 owner/public，分支列表与 SSH 远程引用再确认空仓库后，才添加 origin 并普通 push main；没有 force，也未改动已有 moonshop。

首推为 [8dca496](https://github.com/bzf0654-coder/moonunleash-/commit/8dca4960759826d9f5436c0943c24e5aa47076c5)，公开 commit API 与原始一页说明均已读回确认。保留全部本地真实提交，没有为参赛制造提交数。此前反复 404 的是不同的无末尾连字符地址；旧阻塞已解除，不再要求用户重建。

Git 的 MSYS SSH 包装层在工作区沙盒仍触发 IPC 权限错误；批准后对同一完整命令重试，空引用检查和首次推送均成功。未修改全局代理或主机密钥校验。

## 首轮云端验收：确有失败

[SDK checks #1](https://github.com/bzf0654-coder/moonunleash-/actions/runs/44090981004)，head `8dca4960759826d9f5436c0943c24e5aa47076c5`：

| 目标 | 实际 job 结论 |
|---|---|
| JS | success |
| wasm-gc | success |
| wasm | failure，Type check and test 步骤 |
| native | failure，Type check and test 步骤 |

[公开 API 逐步记录](<../artifacts/ci-run-44090981004.json>)保留 run、目标、步骤及新产物元数据。四份产物都存在不等于四个目标通过；失败目标可能只有工具链信息。此文件不冒称下载过产物内容，也不凭元数据猜测确切编译器版本。

下载旧 job 详细日志的公开 API 返回 403、要求管理员权限；公开 annotations 当时只有进程退出码。没有绕过权限获取旧日志。下一次受控运行新增[诊断器](<../tools/ci-command.mjs>)：保存新鲜完整 stdout/stderr、保持子进程失败退出码、将失败诊断和实际工具链以转义后的公开 annotation 输出。日志回显期间暂停工作流命令解析；负向控制验证退出码 7 和两个输出流均被保留。不删除断言、不改变冻结语料，也不把日志改造称为 SDK 修复。

状态读取可复现（只读，无需 Token）：

```sh
node tools/ci-status.mjs 44090981004 8dca4960759826d9f5436c0943c24e5aa47076c5
```

该已失败 run 的读取器预期非零退出；证据先保存，再报告失败，不把读取失败结论包装为绿色。后续重跑须按实际 SHA 与 run 单独记录。

## 第二轮定位与修复候选

[SDK checks #2](https://github.com/bzf0654-coder/moonunleash-/actions/runs/44092864629) 对 c6b088c 再次给出 JS/wasm-gc 成功、wasm/native 失败；[逐步状态](<../artifacts/ci-run-44092864629.json>)与首轮分别保留。新 annotation 明确显示：

- 实际工具链为 moon 0.1.20261117 (eb64713)、moonc v0.10.21+06da1ed44 (2026-11-16)、moonrun 0.1.20261117。
- [wasm 编译诊断](https://api.github.com/repos/bzf0654-coder/moonunleash-/check-runs/134072258870/annotations)及 [native 诊断](https://api.github.com/repos/bzf0654-coder/moonunleash-/check-runs/134072258125/annotations) 都报旧 `@http.request` 不存在，并产生级联 unused_async 错误；不是已观察到的单测逻辑失败。
- 本机 2026-11-04 的接口仍有该函数，而当前上游改为 request_stream。未降级工具链、关闭 deny-warn 或删除测试。

修复候选改用两份已查接口共有的 ClientConnection 构造与 request 方法，显式分离 origin 与原始 path；连接建立后先注册 defer close，再发请求。它仍逐块检查字节限额、拒绝重定向，不换成无界聚合响应。新增白盒回归覆盖端口、嵌套路径、编码路径、IPv6 authority 和保留双斜线；公开 SDK 接口无变化。

本机旧工具链复验已通过：wasm **36/36**、wasm-gc **26/26**、JS **26/26**、native 类型检查及原有真实 loopback HTTP 故障测试。**这仍不是新工具链云端通过；须等待修复提交的独立 CI 结果。**

## 第三轮：四目标实际通过

修复提交 [9bd4255](https://github.com/bzf0654-coder/moonunleash-/commit/9bd4255775b3a654ab22fd76569ae99e3bb1f45f) 的 [SDK checks #3](https://github.com/bzf0654-coder/moonunleash-/actions/runs/44096693547) 结论为 **success**，JS、wasm-gc、wasm、native 四个 job 及其检查/测试、规范校验、离线示例步骤均成功。[本轮 API 证据](<../artifacts/ci-run-44096693547.json>)与两轮失败分别留存。四份非空、未过期产物的元数据与相同 head SHA 均已核对；没有把历史报告复制成新产物。

Native 的[实际工具链 annotation](https://api.github.com/repos/bzf0654-coder/moonunleash-/check-runs/134085569605/annotations) 确认 moon 0.1.20261117 (eb64713)、moonc v0.10.21+06da1ed44。CI 的规范校验器逐项强制每个目标 93 Pass / 0 Fail / 201 NotRun；本地未下载云端产物内容，不能声称已在本机审读或运行 native 报告。真实 loopback HTTP smoke 本轮仅在 wasm job 执行；不扩大为 native 网络或真实 Unleash 服务端接受证据。

这使 Linux native 从“只有源码/类型检查”推进为云端实际构建测试通过。Windows 本机仍无 C 编译器，真实 Unleash、完整规范、Unicode 分桶迁移、metrics 等限制不因 CI 绿色消失。源码和申报概述现在有可公开核查的技术预览与四目标验证入口，适用于申请立项沟通，不是正式报名或完整 SDK 认证。

## 2026-11-18：策略级变体增量与第五轮四目标通过

当前原生实现首个启用策略、策略变体优先级、groupId/stickiness 分桶与旧配置回退，新增第 16 组的 11 条原始用例。三个本地运行后端现为 **104 Pass / 0 Fail / 190 NotRun**，测试项数为 wasm **43/43**、wasm-gc/JS 各 **33/33**；Windows native 仍只有类型检查。

新增差分 v2 为 **11/11 官方 + 1536/1536 矩阵**，0 参考异常；v1 的省略 parameters 参考异常与原始输入保留，见 [M1 记录](<STRATEGY_VARIANTS.md>)。既有 93/4608/48 差分没有变更，20 条 Unicode 差异仍在。版权整改保留了 `Copyright 2020 Bricks Software AS`、原许可和源文件改编说明。

源码提交 [25b1313](https://github.com/bzf0654-coder/moonunleash-/commit/25b13135f5cf9ed01c460dd3e587ab44ab9d5756) 已实际推送。第一次批准的 SSH 推送在上传时被远端断开，之后先核对公开分支仍停在旧 SHA，再重试；未 force push 或改写历史。重试触发的 [SDK checks #5](https://github.com/bzf0654-coder/moonunleash-/actions/runs/44337305293) 为 **success**，native、wasm-gc、JS、wasm 四个 job、检查测试、逐例规范校验与离线示例均成功，JS 新变体差分所在步骤也成功。

[本轮 API 证据](<../artifacts/ci-run-44337305293.json>)保留 job/step 状态及四份非空、未过期、同 SHA 产物的元数据；不声称下载了产物内容或核实了本次安装的具体编译器版本。本轮 Linux native 的规范门槛已是 104 Pass / 0 Fail / 190 NotRun，不再只引用旧 93 条的结果。申请书完整 JSON 也在本地 MoonBit JS 内核实跑 **7/7** 正负例通过；这不是从真实服务端抓包。真实 OSS v7.4.0 互通仍未完成。

## 身份与报名边界

仓库所有者和本次 push actor 是 bzf0654-coder。历史提交沿用本机原有 Git identity，GitHub 将作者映射为 fbzqqqq；未擅自更改全局 identity 或重写作者历史。申请人需要自行确认两者关系及参赛贡献归属，不能由代理推定为同一人。

源码公开不等于正式报名。团队/个人资料、章程确认、入群及表单提交仍需申请人处理或明确授权；无回执不称报名成功。当前完整规范和真实互通状态以本页顶部与验收记录为准；历史段落保留当时边界。Mooncakes 发布与生产就绪仍不作已完成声明。
