# 发布配置前，检查哪些决定会变

[下载离线演示](https://raw.githubusercontent.com/bzf0654-coder/moonunleash-/main/docs/demo.zip)，解压并打开 `demo.html`。进入「变更预检」。页面使用 [MoonUnleash 0.2.0](https://mooncakes.io/docs/bzf0654-coder/sdk@0.2.0) 在内存中分别评估两份快照，无需令牌或在线服务。请使用脱敏的配置和上下文。

## 试一次灰度调整

默认样例把结算功能从用户 1、2 调整到用户 2、3，同时更改变体下发内容。预览入口依赖结算功能。每个上下文先查询子项，再查询父项。

| 上下文 | 预览 | 结算 |
| --- | --- | --- |
| 1 | 关闭 | 关闭 |
| 2 | 保持开启 | 仍为同一变体，下发内容变化 |
| 3 | 开启 | 开启 |

共 6 条决定，新增开启 2 条、关闭 2 条、仅内容变化 1 条、未变 1 条。切换到「仅改内容」会看到 2 条内容变化。切到「坏配置」可检查错误位置。编辑后按 Ctrl / ⌘ + Enter 重新运行。「隐藏未变化项」只过滤屏幕，保存的 JSON 始终包含全部决定。

## 输入与解释

[完整输入示例](../tools/playground/sample.mbt)和[比较逻辑](../tools/playground/compare.mbt)采用同一套结构。

| 字段 | 约定 |
| --- | --- |
| `before`、`after` | 两份完整的 Unleash 配置快照。分别校验，任一失败都不输出部分结果 |
| `names` | 1 至 8 个不重复的开关名，每个长度 1 至 128 |
| `contexts` | 1 至 32 条上下文，输出按输入顺序从 1 编号 |

每条上下文在每份快照上各调用一次 [`resolve_many`](RESOLUTION.md)。父依赖和直接查询在各自批次中复用同一个决定。未提供 `currentTime` 时固定为 `2026-12-01T00:00:00Z`。随机策略每次取 0.5，`draw_calls` 给出两份配置的总调用数。这个固定取值便于复现，无法代表线上随机人群占比。

每条决定只计入一个分类，优先顺序为开启或关闭、变体、下发内容、原因、未变。若变体和内容同时变化，另设 `payload_changed`。只有原因变化的上下文不计入 `affected_contexts`。成功报告包含序号、开关名、原因、变体名和变化标记，省略原始上下文和 payload 值。对外分享前仍需检查名称。

输入最多 65,536 个 UTF-16 单元和 66 层 JSON 容器，拒绝重复键。预检不发送计数，不更新线上配置。适用范围参见[兼容性](COMPATIBILITY_SCOPE.md)与 [Unicode 分桶差异](UNICODE.md)。

## 命令行复现

在已克隆的仓库根目录开始。需要 [MoonBit](https://www.moonbitlang.com/download/) 且 `moonc >= 1.0.0-rc3`。首次解析 Mooncakes 依赖需要网络。

```sh
cd tools/playground
moon update
moon test --target wasm-gc --release --deny-warn
moon run cmd/compare --target wasm-gc -- --example
moon run cmd/compare --target wasm-gc -- --json '{"before":{"version":2,"features":[]},"after":{"version":2,"features":[{"name":"beta","enabled":true,"strategies":[]}]},"names":["beta"],"contexts":[{"userId":"u1"},{}]}'
```

默认样例输出上表中的 6 条决定。最后一条命令为两个上下文打开 beta，返回 `counts.opened = 2`。 示例中的单引号适用于 Bash 和 PowerShell 7.3 以上。退出码 0 表示结果可用，1 表示输入错误，2 表示命令参数不符合用法。调用方需要检查退出码。敏感输入不要放进命令历史。

## 构建和核验下载包

回到仓库根目录。构建需要 Node.js 24 与 MoonBit。最后一条验证命令需要 PowerShell 7.3 以上。

```sh
cd ../..
node tools/playground/build.mjs
pwsh -NoProfile -File tools/playground/archive.ps1
```

[构建脚本](../tools/playground/build.mjs)比对 25 个已安装文件与当前仓库中的原始字节，执行应用的 Wasm-GC 和 JS 优化测试，并对照命令行与浏览器计算入口的输出。可打开 `ci-output/demo.html` 查看本机构建。依赖已缓存时可加 `--cached` 跳过索引刷新。

[仓库下载包](demo.zip)仅含页面和 `browser-build.json`。许可和来源放在页面底部。报告中的 `release_commit` 对应固定库标签。`source_sha256` 覆盖应用源文件、接口、测试、构建脚本和模板，按相对路径排序，对统一为 LF 的文件计算 SHA-256，再对紧凑的 `[路径, 摘要]` 数组计算 SHA-256。另有示例结果、输入、编译引擎和页面的独立摘要。

[归档检查](../tools/playground/archive.ps1)检查归档结构与内含页面、引擎、输入的摘要，对照本机构建的依赖、源文件、输入、示例结果和检查项。不同系统的编译产物可能有字节差异。维护者更新示例后可在完成上述构建后用 `pwsh -NoProfile -File tools/playground/archive.ps1 -Create` 重新生成下载包。
