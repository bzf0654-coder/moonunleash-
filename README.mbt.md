# MoonUnleash

在 MoonBit 服务里本地判断功能开关、读取实验变体和 payload。核心支持 Wasm、Wasm-GC、JavaScript 和 Linux native。在线客户端支持 Wasm 和 Linux native。这个社区移植项目面向 Unleash OSS 7.4.0 的一组固定接口，没有官方 SDK 认证。

## 先试一批判定

在自己的模块中运行 `moon add bzf0654-coder/sdk@0.2.0`。在调用方的 `moon.pkg` 中导入 `import { "bzf0654-coder/sdk", }`，将下面两个测试复制到 `use.mbt`，运行 `moon test --target wasm-gc`。求值不需要服务端或令牌。

```moonbit nocheck
///|
test "child and model share one assignment" {
  let state = @sdk.Snapshot::parse(
    (
      #|{"version":2,"features":[
      #| {"name":"model","enabled":true,"strategies":[{"name":"default","variants":[{"name":"new","weight":1000,"payload":{"type":"string","value":"v2"}}]}]},
      #| {"name":"preview","enabled":true,"dependencies":[{"feature":"model","variants":["new"]}],"strategies":[]}
      #|]}
    ),
  )
  let ctx = @sdk.Context::new(user_id="alice")
  let results = state.resolve_many(["preview", "model", "missing"], ctx)
  assert_true(results[0].decision.enabled)
  assert_eq(results[1].variant.payload.map(fn(p) { p.value }), Some("v2"))
  assert_eq(results[2].decision.reason, "not_found")
}
```

每项输出保留输入顺序。一个功能可能已经开启却没有变体，开关状态请读 `decision.enabled`。同一批中的父开关和重复项只求值一次。若业务只要求布尔值且需指定 fallback，可使用 `evaluate_many`。

## 最近有效快照和过期边界

```moonbit nocheck
///|
test "last good expires at the configured limit" {
  let store = @sdk.SnapshotStore::new(stale_after_ms=20L, max_stale_ms=50L)
  let flags =
    #|{"version":2,"features":[{"name":"checkout","enabled":true,"strategies":[]}]}
  assert_eq(store.install(flags, 100L), 1L)
  store.record_failure("connection")
  let ctx = @sdk.Context::new()
  let old = store.resolve_many(["checkout"], ctx, 120L)
  assert_true(old.stale && old.results[0].decision.enabled)
  let expired = store.resolve_many(["checkout"], ctx, 150L)
  assert_eq(expired.results[0].decision.reason, "expired")
  assert_false(expired.results[0].decision.enabled)
}
```

`SnapshotStore` 由单个所有者管理，调用者提供单调毫秒时间。在线包 `bzf0654-coder/sdk/online` 的 `with_client` 在作用域内负责注册、轮询、ETag、超时、退避和基础计数。每次 `resolve_many` 只读取当前内存快照。令牌应通过调用方的环境配置提供。

[三个业务场景](https://github.com/bzf0654-coder/moonunleash-/blob/main/docs/RESOLUTION.md) · [在线客户端示例](https://github.com/bzf0654-coder/moonunleash-/tree/main/cmd/live) · [兼容范围](https://github.com/bzf0654-coder/moonunleash-/blob/main/docs/COMPATIBILITY_SCOPE.md) · [许可和来源](https://github.com/bzf0654-coder/moonunleash-/blob/main/THIRD_PARTY.md)

对非 ASCII 标识使用未归一化的 UTF-8 字节。与固定 Node 参考在部分 Unicode 分桶上存在差异，跨语言灰度上线前需核对人群。暂不提供 SSE 和落盘缓存。采用 Apache-2.0 许可。
