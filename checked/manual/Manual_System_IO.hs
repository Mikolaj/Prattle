{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.System.IO of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_System_IO where

import qualified Prelude as P__
import Prelude
import GHC.Internal.System.IO


io_273 :: IO ()  -- IO ()
io_273 = (
    (
      putChar 'x'
      )
  )

io_276 :: IO ()  -- IO ()
io_276 = (
    (
      putChar '\0042'
      )
  )

io_291 :: IO ()  -- IO ()
io_291 = (
    (
      putStr "Hello, World!"
      )
  )

io_294 :: IO ()  -- IO ()
io_294 = (
    (
      putStr "\0052\0042\0050"
      )
  )

io_318 :: IO ()  -- IO ()
io_318 = (
    (
      print [1, 2, 3]
      )
  )

io_325 :: IO ()  -- IO ()
io_325 = (
    (
      print "λ :D"
      )
  )

io_331 :: IO ()  -- IO ()
io_331 = (
    (
      print [(n, 2^n) | n <- [0..8]]
      )
  )

io_344 :: IO ()  -- IO Char
io_344 = (P__.>>= P__.print) (
    (
      getChar
      )
  )

io_347 :: IO ()  -- IO Char
io_347 = (P__.>>= P__.print) (
    (
      getChar
      )
  )

io_361 :: IO ()  -- IO String
io_361 = (P__.>>= P__.print) (
    (
      getLine
      )
  )

io_365 :: IO ()  -- IO String
io_365 = (P__.>>= P__.print) (
    (
      getLine
      )
  )

io_380 :: IO ()  -- IO ()
io_380 = (
    (
      getContents >>= putStr
      )
  )

io_387 :: IO ()  -- IO ()
io_387 = (
    (
      getContents >>= print . length
      )
  )

io_404 :: IO ()  -- IO ()
io_404 = (
    (
      getContents' >>= putStr
      )
  )

io_410 :: IO ()  -- IO ()
io_410 = (
    (
      getContents' >>= print . length
      )
  )

io_430 :: IO ()  -- IO ()
io_430 = (
    (
      interact (\str -> str ++ str)
      )
  )

io_436 :: IO ()  -- IO ()
io_436 = (
    (
      interact (const ":D")
      )
  )

io_439 :: IO ()  -- IO ()
io_439 = (
    (
      interact (show . words)
      )
  )

io_457 :: IO ()  -- IO String
io_457 = (P__.>>= P__.print) (
    (
      readFile "~/hello_world"
      )
  )

io_460 :: IO ()  -- IO [Char]
io_460 = (P__.>>= P__.print) (
    (
      take 5 <$> readFile "/dev/zero"
      )
  )

io_484 :: IO ()  -- IO String
io_484 = (P__.>>= P__.print) (
    (
      writeFile "hello" "world" >> readFile "hello"
      )
  )

io_487 :: IO ()  -- IO ()
io_487 = (
    (
      writeFile "~/" "D:"
      )
  )

io_524 :: IO ()  -- IO Integer
io_524 = (P__.>>= P__.print) (
    (
      fmap (+ 5) readLn
      )
  )

io_528 :: IO ()  -- IO String
io_528 = (P__.>>= P__.print) (
    (
      readLn :: IO String
      )
  )

io_543 :: IO ()  -- IO Integer
io_543 = (P__.>>= P__.print) (
    (
      fmap (+ 1) (readIO "1")
      )
  )

io_546 :: IO ()  -- IO ()
io_546 = (
    (
      readIO "not quite ()" :: IO ()
      )
  )

io_580 :: IO ()  -- IO ()
io_580 = (
    (
      hPrint stdout [1,2,3]
      )
  )

io_583 :: IO ()  -- IO ()
io_583 = (
    (
      hPrint stdin [4,5,6]
      )
  )

io_602 :: IO ()  -- IO [Int]
io_602 = (P__.>>= P__.print) (
    (
      take 3 <$> fixIO (\x -> putStr ":D" >> (:x) <$> readLn @Int)
      )
  )

io_609 :: IO ()  -- IO String
io_609 = (P__.>>= P__.print) (
    (
      fixIO (\x -> putStr x >> pure ('x' : x))
      )
  )

