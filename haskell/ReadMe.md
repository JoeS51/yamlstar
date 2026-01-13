# YAMLStar Haskell Binding

Pure YAML 1.2 loader for Haskell using the `libyamlstar` shared library.

## Overview

YAMLStar is a Haskell binding for the [YAMLStar](https://github.com/yaml/yamlstar) library - a pure YAML 1.2 implementation written in Clojure. This binding provides a fast, spec-compliant YAML parser using FFI.

## Quick Start

```haskell
import YAMLStar
import Data.Aeson (Value)

main :: IO ()
main = withYAMLStar $ \ys -> do
    -- Load YAML to dynamic Value type
    result <- load ys "key: value"
    case result of
        Left err -> print err
        Right (val :: Value) -> print val

    -- Load multiple documents
    docs <- loadAll ys "---\ndoc1\n---\ndoc2"
    case docs of
        Left err -> print err
        Right (vals :: [String]) -> mapM_ putStrLn vals
```

## Installation

Add to your `cabal` file:

```cabal
build-depends:
    yamlstar
    , aeson
```

Or with Stack, add to `stack.yaml`:

```yaml
extra-deps:
  - yamlstar-0.1.0
```

### Installing the Shared Library

The binding requires `libyamlstar.so` (or `.dylib` on macOS) to be available at runtime.

**Option 1: Build from source**
```bash
cd libyamlstar
make native
```

**Option 2: Install to system**
```bash
# Copy to system library directory
sudo cp libyamlstar/lib/libyamlstar.so.0.1.0-SNAPSHOT /usr/local/lib/
# or on macOS:
sudo cp libyamlstar/lib/libyamlstar.dylib.0.1.0-SNAPSHOT /usr/local/lib/
```

**Option 3: Use LD_LIBRARY_PATH**
```bash
export LD_LIBRARY_PATH=/path/to/libyamlstar/lib:$LD_LIBRARY_PATH
# or on macOS:
export DYLD_LIBRARY_PATH=/path/to/libyamlstar/lib:$DYLD_LIBRARY_PATH
```

## API Reference

### Types

```haskell
-- | A YAMLStar instance wrapping the libyamlstar library.
data YAMLStar

-- | Errors that can occur when using YAMLStar.
data YAMLStarError
    = LibraryNotFound String
    | GraalVMError Int
    | FFIError String
    | YAMLParseError { errorCause :: Text, errorType :: Text }
    | JSONError Text
```

### Initialization

#### `newYAMLStar :: IO YAMLStar`

Creates a new YAMLStar instance. This initializes the GraalVM isolate for thread-safe YAML parsing.

#### `closeYAMLStar :: YAMLStar -> IO ()`

Closes a YAMLStar instance and releases resources.

#### `withYAMLStar :: (YAMLStar -> IO a) -> IO a`

Bracket-style resource management. Recommended way to use YAMLStar.

```haskell
withYAMLStar $ \ys -> do
    result <- load ys "key: value"
    -- handle result
```

### Loading YAML

#### `load :: FromJSON a => YAMLStar -> String -> IO (Either YAMLStarError a)`

Loads a single YAML document and deserializes it into type `a`.

```haskell
-- Load to dynamic Value
result <- load ys "key: value" :: IO (Either YAMLStarError Value)

-- Load to typed data
data Config = Config { host :: String, port :: Int }
    deriving (Generic, FromJSON)

result <- load ys "host: localhost\nport: 8080" :: IO (Either YAMLStarError Config)
```

#### `loadAll :: FromJSON a => YAMLStar -> String -> IO (Either YAMLStarError [a])`

Loads all YAML documents from a multi-document string.

```haskell
result <- loadAll ys "---\ndoc1\n---\ndoc2" :: IO (Either YAMLStarError [String])
```

#### `version :: YAMLStar -> IO (Either YAMLStarError String)`

Returns the version string of the underlying YAMLStar library.

## Features

- **100% YAML 1.2 Core Schema Compliance**: Implements the full YAML 1.2 specification
- **Type-Safe**: Generic deserialization using Aeson's `FromJSON`
- **Resource-Safe**: Bracket-style API with `withYAMLStar`
- **Thread-Safe**: Each `YAMLStar` instance has its own GraalVM isolate

## Known Limitations

- **Special Float Values**: While YAML 1.2 supports `.inf`, `-.inf`, and `.nan`, these values cannot be serialized to JSON by the underlying library and will result in an error

## Examples

### Loading a Configuration File

```haskell
{-# LANGUAGE DeriveGeneric #-}
{-# LANGUAGE DeriveAnyClass #-}

import GHC.Generics (Generic)
import Data.Aeson (FromJSON)
import YAMLStar

data DatabaseConfig = DatabaseConfig
    { host :: String
    , port :: Int
    , database :: String
    } deriving (Show, Generic, FromJSON)

data AppConfig = AppConfig
    { db :: DatabaseConfig
    , debug :: Bool
    } deriving (Show, Generic, FromJSON)

main :: IO ()
main = withYAMLStar $ \ys -> do
    let yaml = unlines
            [ "db:"
            , "  host: localhost"
            , "  port: 5432"
            , "  database: myapp"
            , "debug: true"
            ]
    result <- load ys yaml
    case result of
        Left err -> putStrLn $ "Error: " ++ show err
        Right (config :: AppConfig) -> print config
```

### Processing Multiple Documents

```haskell
import YAMLStar
import Data.Aeson (Value)

main :: IO ()
main = withYAMLStar $ \ys -> do
    let yaml = "---\nname: Alice\n---\nname: Bob\n---\nname: Charlie"
    result <- loadAll ys yaml
    case result of
        Left err -> print err
        Right (docs :: [Value]) -> mapM_ print docs
```

## Testing

```bash
make test
```

Or with cabal directly:

```bash
LD_LIBRARY_PATH=../libyamlstar/lib cabal test
```

## YAML 1.2 Core Schema

YAMLStar implements the YAML 1.2 Core Schema with the following type mappings:

| YAML Type | Haskell Type |
|-----------|--------------|
| `!!null` | `Nothing`, `()` |
| `!!bool` | `Bool` |
| `!!int` | `Int`, `Integer`, etc. |
| `!!float` | `Double`, `Float` |
| `!!str` | `String`, `Text` |
| `!!map` | `Object`, records via `FromJSON` |
| `!!seq` | `[a]`, `Vector a` |

## Requirements

- GHC 8.10 or higher
- Cabal 3.0 or higher
- `libyamlstar` shared library (built with GraalVM)
- Linux or macOS (other platforms not yet supported)

## Dependencies

- `aeson` - JSON parsing and `FromJSON` typeclass
- `text` - Text type support
- `bytestring` - Efficient byte handling
- `hspec` - Testing framework (test dependency)

## License

MIT License - Copyright 2024 yaml.org

See [License](License) file for details.

## Related Projects

- [YAMLStar](https://github.com/yaml/yamlstar) - Core YAML 1.2 implementation in Clojure
- [YAMLScript](https://github.com/yaml/yamlscript) - Programming language that compiles to YAML
