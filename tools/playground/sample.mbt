///|
fn release_flags(users : String, payload : String) -> Json {
  {
    "version": 2,
    "features": [
      {
        "name": "checkout",
        "enabled": true,
        "strategies": [
          { "name": "userWithId", "parameters": { "userIds": users } },
        ],
        "variants": [
          {
            "name": "standard",
            "weight": 1000,
            "payload": { "type": "string", "value": payload },
          },
        ],
      },
      {
        "name": "preview",
        "enabled": true,
        "strategies": [],
        "dependencies": [{ "feature": "checkout" }],
      },
    ],
  }
}

///|
#export_name("sampleChange")
pub fn sample_change() -> String {
  let example : Json = {
    "before": release_flags("user-1,user-2", "compact"),
    "after": release_flags("user-2,user-3", "expanded"),
    "names": ["preview", "checkout"],
    "contexts": [
      { "userId": "user-1" },
      { "userId": "user-2" },
      { "userId": "user-3" },
    ],
  }
  example.stringify()
}
