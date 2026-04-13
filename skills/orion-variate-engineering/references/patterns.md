# Orion Variate Patterns

## Value Types And Dictionaries

```rust
use orion_variate::{ValueDict, ValueObj, ValueType, ValueVec};

let mut dict = ValueDict::new();
dict.insert("Host", ValueType::from("example.com"));
dict.insert("Port", ValueType::from(8080u64));

assert_eq!(
    dict.get_case_insensitive("host"),
    Some(&ValueType::from("example.com")),
);

let mut obj = ValueObj::new();
obj.insert("host".to_string(), ValueType::from("example.com"));
obj.insert("port".to_string(), ValueType::from(8080u64));

let list: ValueVec = vec![ValueType::from("read"), ValueType::from("write")];
let nested = ValueType::Obj(obj);
let scopes = ValueType::List(list);
```

Use `ValueType::variant_name()`, `len()`, `is_empty()`, and `update_from_str(...)` for type-aware mutation.

## Environment Evaluation

```rust
use orion_variate::{EnvChecker, EnvDict, EnvEvaluable, ValueDict, ValueType};

let mut env = EnvDict::new();
env.insert("DB_URL", ValueType::from("postgresql://localhost/mydb"));
env.insert("API_KEY", ValueType::from("secret"));

let template = "db=${DB_URL}, key=${API_KEY}, mode=${MODE:dev}".to_string();
assert!(template.needs_env_eval());
assert_eq!(template.list_env_vars(), vec!["DB_URL", "API_KEY", "MODE"]);

let rendered = template.env_eval(&env);
assert_eq!(rendered, "db=postgresql://localhost/mydb, key=secret, mode=dev");

let mut dict = ValueDict::new();
dict.insert("ROOT", ValueType::from("/srv/app"));
dict.insert("LOG_DIR", ValueType::from("${ROOT}/logs"));
let evaluated = dict.env_eval(&EnvDict::new());
assert_eq!(
    evaluated.get_case_insensitive("log_dir"),
    Some(&ValueType::from("/srv/app/logs")),
);
```

Resolution order is `EnvDict`, then system environment, then default value, then unchanged placeholder.

## Variable Collections

```rust
use orion_variate::{EnvDict, EnvEvaluable, Mutability, ValueDict, VarCollection, VarDefinition};

let vars = vec![
    VarDefinition::from(("app_name", "gateway")).with_mut_immutable(),
    VarDefinition::from(("env", "${APP_ENV:dev}")).with_mut_system(),
    VarDefinition::from(("workers", 4u64)).with_mut_module(),
];

let mut collection = VarCollection::define(vars);

let dict: ValueDict = collection.value_dict().env_eval(&EnvDict::new());
assert_eq!(dict.get_case_insensitive("env").unwrap().to_string(), "dev");

collection.mark_vars_scope(); // useful after serde deserialization
assert_eq!(collection.module_vars()[0].mutability(), &Mutability::Module);
```

When deserializing `VarCollection`, call `mark_vars_scope()` if you need the group-derived mutability restored in memory, because the field is skipped in serde.

## Origin-Aware Merge

```rust
use orion_variate::{OriginDict, ValueType, VarCollection, VarDefinition};

let mut defaults = OriginDict::new();
defaults.insert("timeout", ValueType::from(30u64));
defaults.set_source("defaults");

let locked = OriginDict::from(VarCollection::define(vec![
    VarDefinition::from(("api_key", "default-secret")).with_mut_immutable(),
]));

let mut user = OriginDict::new();
user.insert("timeout", ValueType::from(60u64));
user.insert("api_key", ValueType::from("user-secret"));
user.set_source("user");

defaults.merge(&user);      // timeout is overwritten because the old value is mutable
let mut locked = locked;
locked.merge(&user);        // api_key is not overwritten because the old value is immutable
```

Use `OriginValue::from(value).with_origin("source").with_mutability(...)` when constructing individual values.

## Working Directory And Project Root

```rust
use orion_variate::{find_project_root, find_project_root_from, setup_start_env_vars, CwdGuard};

let original = std::env::current_dir()?;
{
    let _guard = CwdGuard::change("/tmp")?;
    assert_eq!(std::env::current_dir()?, std::path::PathBuf::from("/tmp"));
}
assert_eq!(std::env::current_dir()?, original);

let maybe_root = find_project_root();
setup_start_env_vars()?; // sets GXL_OS_SYS, GXL_START_ROOT, GXL_PRJ_ROOT
```

`find_project_root` searches upward for `_gal/project.toml`.

## Error Handling

```rust
use orion_variate::{ValueType};

let mut port = ValueType::from(8080u64);
port.update_from_str("not-a-number")?; // returns VarsResult<()> with VarsReason::Format
```

`VarsReason::Format` has error code `501`; `VarsReason::UnKnow` has error code `502`; `VarsReason::Uvs` delegates to `orion-error`.

## Validation Commands

Run from `orion-variate/`:

```bash
cargo fmt --all -- --check
cargo clippy --all-targets --all-features -- -D warnings
cargo test --all-features -- --test-threads=1
cargo run --example test_multiline_json
```
