///|
fn main {
  let args = @env.args()
  let n = args.length()
  let count = n - host_args
  let response = if count == 1 && args[n - 1] == "--example" {
    @demo.compare_rollouts(@demo.sample_change())
  } else if count == 2 && args[n - 2] == "--json" {
    @demo.compare_rollouts(args[n - 1])
  } else {
    println(
      "Usage: moon run cmd/compare --target wasm-gc -- [--example | --json REQUEST]",
    )
    @env.exit(2)
  }
  println(response)
  if !(try! (@json.parse(response[:]) is { "ok": true, .. })) {
    @env.exit(1)
  }
}

///|
/// Node supplies the interpreter and the script. Moonrun supplies one path.
#cfg(target="js")
let host_args : Int32 = 2

///|
#cfg(not(target="js"))
let host_args : Int32 = 1
