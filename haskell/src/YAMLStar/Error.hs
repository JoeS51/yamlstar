-- Copyright 2024 yaml.org
-- MIT License

-- |
-- Module      : YAMLStar.Error
-- Description : Error types for YAMLStar
-- License     : MIT
-- Maintainer  : ingy@ingy.net
--
-- This module provides error types for the YAMLStar binding.

module YAMLStar.Error
    ( YAMLStarError(..)
    ) where

import Control.Exception (Exception)
import Data.Text (Text)
import qualified Data.Text as T

-- | Errors that can occur when using YAMLStar.
data YAMLStarError
    = -- | The libyamlstar library was not found.
      LibraryNotFound !String
    | -- | An error from the GraalVM runtime.
      GraalVMError !Int
    | -- | An error in the FFI layer.
      FFIError !String
    | -- | A YAML parsing error from libyamlstar.
      YAMLParseError
        { errorCause :: !Text
        , errorType  :: !Text
        }
    | -- | An error while decoding the JSON response.
      JSONError !Text
    deriving (Eq)

instance Show YAMLStarError where
    show (LibraryNotFound path) =
        "YAMLStar library not found. Searched: " ++ path ++
        "\nTry: cd libyamlstar && make native" ++
        "\nOr set LD_LIBRARY_PATH to include the library location"
    show (GraalVMError code) =
        "GraalVM error (code " ++ show code ++ ")"
    show (FFIError msg) =
        "FFI error: " ++ msg
    show (YAMLParseError cause typ) =
        "YAML parsing error: " ++ T.unpack cause ++
        " (type: " ++ T.unpack typ ++ ")"
    show (JSONError msg) =
        "JSON decoding error: " ++ T.unpack msg

instance Exception YAMLStarError
