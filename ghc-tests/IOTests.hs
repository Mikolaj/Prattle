-- | Small programs that write output, to test how measure.py runs @main@:
-- for each, the expected output is that of GHC. The last ones end with an
-- uncaught exception.
module IOTests where

import Control.Monad
import System.Exit
import System.IO

io_none, io_line, io_order, io_loop, io_nested, io_result, io_lazy, io_stderr, io_unicode, io_char, io_long, io_local, io_fixed, io_throw, io_throwInside, io_throwText, io_fail, io_throwLate, io_ioError, io_exit, io_neverThrown :: IO ()
io_none = pure ()
io_line = putStrLn "one line"
io_order = putStr "a" >> putStr "" >> putStrLn "b" >> print (Just 'c') >> putStr "no newline"
io_loop = forM_ [1 .. 5 :: Int] $ \i -> when (odd i) (print i) >> unless (odd i) (putStrLn (replicate i '*'))
io_nested = do { xs <- forM "xyz" (\c -> [c, c] <$ putChar c); putStrLn (concat xs) }
io_result = do { n <- foldM (\s i -> s + i <$ print s) 0 [1 .. 4 :: Integer]; print n }
io_lazy = do { let { x = error "never looked at" :: Int }; y <- pure x; let { f _ = "fine" }; putStrLn (f y); _ <- pure undefined; mapM_ putStrLn (take 2 (cycle ["p", "q"])) }
io_stderr = hPutStrLn stderr "to stderr" >> hSetBuffering stdout NoBuffering >> hPutStr stdout "to stdout" >> hFlush stdout >> hPrint stderr (3 :: Int)
io_unicode = putStrLn "caf\233 \8594 \128512 \"\\\t|" >> print "caf\233 \8594\1234"
io_char = mapM_ (hPutChar stdout) ['a' .. 'z'] >> putChar '\n'
io_long = putStrLn (concatMap show [1 .. 1500 :: Int])
io_local = let { go :: Int -> IO Int; go 0 = pure 0; go n = do { putStr (show n ++ " "); m <- go (n - 1); pure (n + m) } } in go 6 >>= print
io_fixed = sequence_ [ putStrLn (show i ++ [c]) | i <- [1, 2 :: Int], c <- "uv" ]
io_throw = putStrLn "before" >> error "now"
io_throwInside = putStrLn "before" >> putStrLn ("abc" ++ undefined) >> putStrLn "after"
io_throwText = mapM_ (\n -> print (12 `div` n)) [3, 2, 1, 0, -1 :: Int]
io_fail = putStr "x" >> hPutStrLn stderr "y" >> fail "z"
io_throwLate = do { r <- pure (head ([] :: [Int])); putStrLn "not yet"; when (r > 0) (putStrLn "unreached") }
io_ioError = putStrLn "x" >> ioError (userError "z") >> putStrLn "y"
io_exit = putStrLn "x" >> exitFailure >> putStrLn "y"
io_neverThrown = do { let { bad = fail "z" :: IO () }; when (length "ab" > 2) bad; bad `seq` putStrLn "y" }
