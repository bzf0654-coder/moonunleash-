// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "bzf0654-coder/sdk"

version = "0.2.0"

readme = "README.mbt.md"

repository = "https://github.com/bzf0654-coder/moonunleash-"

license = "Apache-2.0"

keywords = [ "unleash", "feature-flags", "sdk", "rollout" ]

preferred_target = "wasm"

description = "Unleash feature flags, consistent batch variants, snapshots and bounded server-side polling for MoonBit"

import {
  "moonbitlang/regexp@0.3.7",
}
