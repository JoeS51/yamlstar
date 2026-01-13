-- Copyright 2024 yaml.org
-- MIT License

{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Main (main) where

import Test.Hspec
import Data.Aeson (Value(..), FromJSON(..), (.:))
import qualified Data.Aeson as Aeson
import qualified Data.Aeson.KeyMap as KM
import Data.Scientific (toRealFloat)
import qualified Data.Text as T
import qualified Data.Vector as V

import YAMLStar

main :: IO ()
main = hspec spec

spec :: Spec
spec = do
    describe "YAMLStar.load" $ do
        it "loads simple scalar" $ withYAMLStar $ \ys -> do
            result <- load ys "hello"
            result `shouldBe` Right ("hello" :: String)

        it "loads integer" $ withYAMLStar $ \ys -> do
            result <- load ys "42"
            result `shouldBe` Right (42 :: Int)

        it "loads float" $ withYAMLStar $ \ys -> do
            result <- load ys "3.14"
            case result of
                Right (n :: Double) -> abs (n - 3.14) `shouldSatisfy` (< 0.001)
                Left err -> expectationFailure $ show err

        it "loads boolean true" $ withYAMLStar $ \ys -> do
            result <- load ys "true"
            result `shouldBe` Right True

        it "loads boolean false" $ withYAMLStar $ \ys -> do
            result <- load ys "false"
            result `shouldBe` Right False

        it "loads null" $ withYAMLStar $ \ys -> do
            result <- load ys "null"
            result `shouldBe` Right (Nothing :: Maybe String)

        it "loads simple mapping" $ withYAMLStar $ \ys -> do
            result <- load ys "key: value"
            case result of
                Right (Object obj) ->
                    KM.lookup "key" obj `shouldBe` Just (String "value")
                Right other -> expectationFailure $ "Expected Object, got: " ++ show other
                Left err -> expectationFailure $ show err

        it "loads nested mapping" $ withYAMLStar $ \ys -> do
            let yaml = unlines
                    [ "database:"
                    , "  host: localhost"
                    , "  port: 5432"
                    ]
            result <- load ys yaml
            case result of
                Right (Object obj) -> do
                    case KM.lookup "database" obj of
                        Just (Object db) -> do
                            KM.lookup "host" db `shouldBe` Just (String "localhost")
                            KM.lookup "port" db `shouldBe` Just (Number 5432)
                        _ -> expectationFailure "Expected 'database' object"
                Right other -> expectationFailure $ "Expected Object, got: " ++ show other
                Left err -> expectationFailure $ show err

        it "loads simple sequence" $ withYAMLStar $ \ys -> do
            result <- load ys "- a\n- b\n- c"
            result `shouldBe` Right (["a", "b", "c"] :: [String])

        it "loads flow sequence" $ withYAMLStar $ \ys -> do
            result <- load ys "[a, b, c]"
            result `shouldBe` Right (["a", "b", "c"] :: [String])

        it "loads flow mapping" $ withYAMLStar $ \ys -> do
            result <- load ys "{key: value}"
            case result of
                Right (Object obj) ->
                    KM.lookup "key" obj `shouldBe` Just (String "value")
                Right other -> expectationFailure $ "Expected Object, got: " ++ show other
                Left err -> expectationFailure $ show err

        it "loads type coercion" $ withYAMLStar $ \ys -> do
            let yaml = unlines
                    [ "string: hello"
                    , "integer: 42"
                    , "float: 3.14"
                    , "bool_true: true"
                    , "bool_false: false"
                    , "null_value: null"
                    ]
            result <- load ys yaml
            case result of
                Right (Object obj) -> do
                    KM.lookup "string" obj `shouldBe` Just (String "hello")
                    KM.lookup "integer" obj `shouldBe` Just (Number 42)
                    case KM.lookup "float" obj of
                        Just (Number n) -> abs (toRealFloat n - 3.14) `shouldSatisfy` (< 0.001)
                        other -> expectationFailure $ "Expected float, got: " ++ show other
                    KM.lookup "bool_true" obj `shouldBe` Just (Bool True)
                    KM.lookup "bool_false" obj `shouldBe` Just (Bool False)
                    KM.lookup "null_value" obj `shouldBe` Just Null
                Right other -> expectationFailure $ "Expected Object, got: " ++ show other
                Left err -> expectationFailure $ show err

        it "loads sequence of mappings" $ withYAMLStar $ \ys -> do
            let yaml = unlines
                    [ "- name: Alice"
                    , "  age: 30"
                    , "- name: Bob"
                    , "  age: 25"
                    ]
            result <- load ys yaml
            case result of
                Right (Array arr) -> do
                    V.length arr `shouldBe` 2
                    case V.toList arr of
                        [Object alice, Object bob] -> do
                            KM.lookup "name" alice `shouldBe` Just (String "Alice")
                            KM.lookup "age" alice `shouldBe` Just (Number 30)
                            KM.lookup "name" bob `shouldBe` Just (String "Bob")
                            KM.lookup "age" bob `shouldBe` Just (Number 25)
                        _ -> expectationFailure "Expected two objects"
                Right other -> expectationFailure $ "Expected Array, got: " ++ show other
                Left err -> expectationFailure $ show err

        it "loads mapping with sequences" $ withYAMLStar $ \ys -> do
            let yaml = unlines
                    [ "colors:"
                    , "  - red"
                    , "  - green"
                    , "  - blue"
                    ]
            result <- load ys yaml
            case result of
                Right (Object obj) ->
                    case KM.lookup "colors" obj of
                        Just (Array arr) -> V.toList arr `shouldBe`
                            [String "red", String "green", String "blue"]
                        other -> expectationFailure $ "Expected colors array, got: " ++ show other
                Right other -> expectationFailure $ "Expected Object, got: " ++ show other
                Left err -> expectationFailure $ show err

        it "loads quoted strings" $ withYAMLStar $ \ys -> do
            result1 <- load ys "\"hello world\""
            result1 `shouldBe` Right ("hello world" :: String)

            result2 <- load ys "'single quoted'"
            result2 `shouldBe` Right ("single quoted" :: String)

        it "handles empty document" $ withYAMLStar $ \ys -> do
            result <- load ys ""
            result `shouldBe` Right (Nothing :: Maybe Value)

        it "handles whitespace only" $ withYAMLStar $ \ys -> do
            result <- load ys "   \n   "
            result `shouldBe` Right (Nothing :: Maybe Value)

        it "handles malformed YAML with error" $ withYAMLStar $ \ys -> do
            result <- load ys "key: \"unclosed"
            case result :: Either YAMLStarError Value of
                Left _ -> return ()  -- Expected error
                Right _ -> expectationFailure "Expected error for malformed YAML"

    describe "YAMLStar.loadAll" $ do
        it "loads single document" $ withYAMLStar $ \ys -> do
            result <- loadAll ys "hello"
            result `shouldBe` Right (["hello"] :: [String])

        it "loads multiple documents" $ withYAMLStar $ \ys -> do
            result <- loadAll ys "---\ndoc1\n---\ndoc2\n---\ndoc3"
            result `shouldBe` Right (["doc1", "doc2", "doc3"] :: [String])

        it "loads multiple documents with markers" $ withYAMLStar $ \ys -> do
            result <- loadAll ys "---\nfirst\n...\n---\nsecond\n..."
            result `shouldBe` Right (["first", "second"] :: [String])

        it "loads mixed types" $ withYAMLStar $ \ys -> do
            result <- loadAll ys "---\n42\n---\nhello\n---\ntrue"
            case result of
                Right ([n, s, b] :: [Value]) -> do
                    n `shouldBe` Number 42
                    s `shouldBe` String "hello"
                    b `shouldBe` Bool True
                Right other -> expectationFailure $ "Expected 3 values, got: " ++ show other
                Left err -> expectationFailure $ show err

    describe "YAMLStar.version" $ do
        it "returns a version string" $ withYAMLStar $ \ys -> do
            result <- version ys
            case result of
                Right ver -> do
                    ver `shouldSatisfy` (not . null)
                    ver `shouldSatisfy` (\v -> '.' `elem` v)  -- Version should contain dots
                Left err -> expectationFailure $ show err

    describe "YAMLStar instance management" $ do
        it "can load multiple times from same instance" $ withYAMLStar $ \ys -> do
            result1 <- load ys "hello"
            result1 `shouldBe` Right ("hello" :: String)

            result2 <- load ys "42"
            result2 `shouldBe` Right (42 :: Int)

            result3 <- load ys "key: value"
            case result3 of
                Right (Object obj) ->
                    KM.lookup "key" obj `shouldBe` Just (String "value")
                Right other -> expectationFailure $ "Expected Object, got: " ++ show other
                Left err -> expectationFailure $ show err
