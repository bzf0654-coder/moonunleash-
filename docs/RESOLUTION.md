# 同一请求中的开关、原因和变体

如果一个页面先判断能否展示预览按钮，再查询该用户分到的模型，两次独立随机判定可能给出不一致的结果。用 `resolve_many` 一次取得所有结果。在父开关被多个子项引用时，同一批内只决定一次父开关的状态和变体。

在仓库根目录运行 `moon run cmd/rollout --target wasm-gc`。程序检查三个业务场景并打印以下内容，运行不需要令牌或容器。

```text
generation=1 user-1 enterprise checkout=true model=baseline preview=false
generation=1 user-2 enterprise checkout=false model=model-v2 preview=true
generation=1 user-2 free checkout=false model=disabled preview=false
last-good=1 expiry=expired rollback=2 checkout=false
```

[示例源码](../cmd/rollout/main.mbt)中，结算开关只对 user-1 放量。推荐开关要求企业套餐，使用固定 groupId 和用户标识分配两种等权变体。预览开关依赖父开关的 treatment 变体。第二轮模拟更新被拒、继续使用旧快照、到达失效边界、安装回滚版本。应用应从可信身份构造套餐上下文，并独立完成鉴权。

## API 选择

| 调用 | 返回内容 | 适用场景 |
| --- | --- | --- |
| `snapshot.resolve_many(names, ctx)` | 按原顺序返回 `Array[Resolution]` | 持有已解析的私有配置，离线求值 |
| `store.resolve_many(names, ctx, now_ms)` | `ResolvedBatch` 含 `results`、`generation` 和 `stale` | 应用自行控制配置刷新和过期 |
| `client.resolve_many(names, ctx)` | 同上，自动应用客户端默认上下文并记调用次数 | 使用有界 HTTP 轮询的服务 |

每项含 `name`、`decision.enabled`、`decision.reason` 和 `variant`。没有任何变体的已开启功能仍有 `decision.enabled=true` 和 `variant.feature_enabled=true`，此时 `variant.enabled=false`，不能用它代替开关状态。缺失、尚未就绪、过期、时钟不可信、已关闭分别返回 `not_found`、`not_ready`、`expired`、`clock_untrusted`、`closed`，不返回旧 payload。若只需要布尔值或业务自定义 fallback，继续用 `evaluate_many`。

## 一致性与成本

- 请求开始时捕获快照、代次、陈旧状态和请求顺序。传入的时间用于新鲜度计算。日期约束优先使用上下文的 currentTime，缺省时每批捕获一次墙钟时间。
- 按请求顺序解析，遇到依赖时先解析父项。首个匹配策略同时决定原因和变体。重复名称保留原顺序和数量。内部缓存只在本次调用内有效，额外空间与请求长度和访问过的不同名称数成正比。
- 父项仍限定一层。缺失父项、嵌套依赖和环均不放行。禁用父依赖、变体白名单和已开启但无变体的父项沿用原语义。
- 纯快照及状态容器支持注入 `random`。没有稳定身份时，独立请求可能重新抽样。重排互不相关的开关会影响随机源的消费顺序。不要用一次调用的结果推断跨请求粘性。
- 在线调用不发起额外 HTTP。显式请求的每一项计一次 yes/no 和一次变体，包含重复项。内部父依赖不计数。详见[计数语义](METRICS.md)。

[批量回归](../resolution_test.mbt)覆盖子项优先、重复请求、回调修改输入、重入关闭、跨租户、delta、过期和循环依赖。[在线回归](../online/metrics_test.mbt)逐项核对计数。[真实服务客户端](../cmd/server-acceptance/main.mbt)按子项在前的顺序读取真实配置，与[独立控制端](../tools/real-server.mjs)核对代次、名称、变体、payload 和数据库计数。真实 Web 服务只在对应集成任务中使用。
