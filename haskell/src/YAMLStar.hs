-- Copyright 2024 yaml.org
-- MIT License

-- |
-- Module      : YAMLStar
-- Description : Pure YAML 1.2 loader - Haskell binding for libyamlstar
-- License     : MIT
-- Maintainer  : ingy@ingy.net
--
-- YAMLStar is a Haskell binding for the libyamlstar shared library -
-- a pure YAML 1.2 implementation written in Clojure. This binding provides
-- a fast, spec-compliant YAML parser using FFI.
--
-- == Quick Start
--
-- @
-- import YAMLStar
-- import Data.Aeson (Value)
--
-- main :: IO ()
-- main = do
--     ys <- newYAMLStar
--     result <- load ys "key: value"
--     case result of
--         Left err -> print err
--         Right val -> print (val :: Value)
--     closeYAMLStar ys
-- @
--
-- == Using withYAMLStar
--
-- @
-- import YAMLStar
-- import Data.Aeson (Value)
--
-- main :: IO ()
-- main = withYAMLStar $ \\ys -> do
--     result <- load ys "key: value"
--     case result of
--         Left err -> print err
--         Right val -> print (val :: Value)
-- @

{-# LANGUAGE ForeignFunctionInterface #-}

module YAMLStar
    ( -- * Types
      YAMLStar
    , YAMLStarError(..)
      -- * Initialization
    , newYAMLStar
    , closeYAMLStar
    , withYAMLStar
      -- * Loading YAML
    , load
    , loadAll
      -- * Version
    , version
      -- * Constants
    , libYAMLStarVersion
    ) where

import Control.Exception (bracket, throwIO)
import Data.Aeson (FromJSON, Value, eitherDecodeStrict)
import qualified Data.Aeson as Aeson
import qualified Data.Aeson.KeyMap as KM
import Data.ByteString (ByteString)
import qualified Data.ByteString.Char8 as BS8
import qualified Data.Text as T
import Foreign.C.String (CString, newCString, peekCString)
import Foreign.C.Types (CInt(..))
import Foreign.Marshal.Alloc (alloca, free)
import Foreign.Ptr (Ptr, nullPtr)
import Foreign.Storable (peek, poke)

import YAMLStar.Error

-- | The version of the yamlstar library this binding works with.
libYAMLStarVersion :: String
libYAMLStarVersion = "0.1.0-SNAPSHOT"

-- | Opaque pointer to GraalVM isolate
type GraalIsolate = Ptr ()

-- | Opaque pointer to GraalVM isolate thread
type GraalIsolateThread = Ptr ()

-- | A YAMLStar instance wrapping the libyamlstar library.
data YAMLStar = YAMLStar
    { ysIsolate       :: !GraalIsolate
    , ysIsolateThread :: !GraalIsolateThread
    }

-- FFI imports for GraalVM isolate management
foreign import ccall "graal_create_isolate"
    c_graal_create_isolate :: Ptr () -> Ptr GraalIsolate -> Ptr GraalIsolateThread -> IO CInt

foreign import ccall "graal_tear_down_isolate"
    c_graal_tear_down_isolate :: GraalIsolateThread -> IO CInt

-- FFI imports for YAMLStar functions
foreign import ccall "yamlstar_load"
    c_yamlstar_load :: GraalIsolateThread -> CString -> IO CString

foreign import ccall "yamlstar_load_all"
    c_yamlstar_load_all :: GraalIsolateThread -> CString -> IO CString

foreign import ccall "yamlstar_version"
    c_yamlstar_version :: GraalIsolateThread -> IO CString

-- | Create a new YAMLStar instance.
--
-- This initializes a GraalVM isolate for thread-safe YAML parsing.
-- The instance should be closed with 'closeYAMLStar' when done.
--
-- @
-- ys <- newYAMLStar
-- -- use ys
-- closeYAMLStar ys
-- @
newYAMLStar :: IO YAMLStar
newYAMLStar = do
    alloca $ \isolatePtr -> do
        alloca $ \threadPtr -> do
            poke isolatePtr nullPtr
            poke threadPtr nullPtr
            result <- c_graal_create_isolate nullPtr isolatePtr threadPtr
            if result /= 0
                then throwIO $ GraalVMError (fromIntegral result)
                else do
                    isolate <- peek isolatePtr
                    thread <- peek threadPtr
                    return $ YAMLStar isolate thread

-- | Close a YAMLStar instance and release resources.
--
-- This tears down the GraalVM isolate.
closeYAMLStar :: YAMLStar -> IO ()
closeYAMLStar ys = do
    result <- c_graal_tear_down_isolate (ysIsolateThread ys)
    if result /= 0
        then putStrLn "Warning: Failed to tear down yamlstar's GraalVM isolate"
        else return ()

-- | Bracket-style resource management for YAMLStar.
--
-- @
-- withYAMLStar $ \\ys -> do
--     result <- load ys "key: value"
--     -- handle result
-- @
withYAMLStar :: (YAMLStar -> IO a) -> IO a
withYAMLStar = bracket newYAMLStar closeYAMLStar

-- | Load a YAML string and return the first document.
--
-- The result is parsed as JSON and deserialized to the target type.
--
-- @
-- result <- load ys "key: value" :: IO (Either YAMLStarError Value)
-- @
load :: FromJSON a => YAMLStar -> String -> IO (Either YAMLStarError a)
load ys yaml = do
    cYaml <- newCString yaml
    cResult <- c_yamlstar_load (ysIsolateThread ys) cYaml
    free cYaml
    if cResult == nullPtr
        then return $ Left $ FFIError "yamlstar_load returned null"
        else do
            jsonStr <- peekCString cResult
            return $ parseResponse (BS8.pack jsonStr)

-- | Load a YAML string and return all documents.
--
-- @
-- result <- loadAll ys "---\\ndoc1\\n---\\ndoc2" :: IO (Either YAMLStarError [Value])
-- @
loadAll :: FromJSON a => YAMLStar -> String -> IO (Either YAMLStarError [a])
loadAll ys yaml = do
    cYaml <- newCString yaml
    cResult <- c_yamlstar_load_all (ysIsolateThread ys) cYaml
    free cYaml
    if cResult == nullPtr
        then return $ Left $ FFIError "yamlstar_load_all returned null"
        else do
            jsonStr <- peekCString cResult
            return $ parseResponse (BS8.pack jsonStr)

-- | Get the YAMLStar library version.
--
-- @
-- ver <- version ys
-- putStrLn ver  -- "0.1.0-SNAPSHOT"
-- @
version :: YAMLStar -> IO (Either YAMLStarError String)
version ys = do
    cResult <- c_yamlstar_version (ysIsolateThread ys)
    if cResult == nullPtr
        then return $ Left $ FFIError "yamlstar_version returned null"
        else do
            ver <- peekCString cResult
            return $ Right ver

-- | Parse the JSON response from libyamlstar.
--
-- The response is either:
--   { "data": <value> }
-- or:
--   { "error": { "cause": "...", "type": "..." } }
parseResponse :: FromJSON a => ByteString -> Either YAMLStarError a
parseResponse bs =
    case eitherDecodeStrict bs of
        Left err -> Left $ JSONError (T.pack err)
        Right val -> parseYAMLStarResponse val

-- | Parse the YAMLStar response envelope.
parseYAMLStarResponse :: FromJSON a => Value -> Either YAMLStarError a
parseYAMLStarResponse val =
    case val of
        Aeson.Object obj ->
            case KM.lookup "data" obj of
                Just dataVal ->
                    case Aeson.fromJSON dataVal of
                        Aeson.Success a -> Right a
                        Aeson.Error err -> Left $ JSONError (T.pack err)
                Nothing ->
                    case KM.lookup "error" obj of
                        Just (Aeson.Object errObj) ->
                            let cause = maybe "" extractText (KM.lookup "cause" errObj)
                                errType = maybe "" extractText (KM.lookup "type" errObj)
                            in Left $ YAMLParseError cause errType
                        _ -> Left $ JSONError "Invalid response format"
        _ -> Left $ JSONError "Expected object response"
  where
    extractText (Aeson.String t) = t
    extractText _ = ""
