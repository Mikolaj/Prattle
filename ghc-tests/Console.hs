{-# LANGUAGE MagicHash #-}
-- | What a program writes, for @main@ on the machine.
--
-- GHC's @IO a@ is a function from a token to a pair of a token and a result;
-- the token stands for the world, and no program inspects it. Here the token is
-- a 'World'.
--
-- The plugin prints this module like one of GHC's library, and console.cuts
-- replaces GHC's functions that write to a handle by those of this
-- module. Everything else that runs @main@, such as @>>=@ and @return@ of @IO@,
-- is GHC's source.
--
-- @realWorld#@, the token with which @unsafePerformIO@ begins, has no meaning
-- on the machine, so output that is written there is refused and not lost.
module Console (World (..), hPutStr', hPutChar, hFlush, hSetBuffering, stuck) where

import GHC.Exts (Word#, Word (W#))

data World
  = Begin | Out Char World | Err Char World  -- ^ the text so far on stdout and on stderr, its last character first
  | Await String  -- ^ what is still expected on stdout. Any other character leads to 'stuck', and what is written to stderr is dropped. So a run that throws shows how far it came.

-- | On the machine this is a state without a meaning (console.cuts), which is
-- distinguished from an exception.
stuck :: World
stuck = stuck

put :: Word# -> Char -> World -> World
put h !c w = case (w, W# h) of
  (Await text, 1) -> case text of
    d : rest | c == d -> Await rest
    _ -> stuck
  (Await _, _) -> w
  (_, 1) -> Out c w
  _ -> Err c w

putAll :: Word# -> String -> World -> World
putAll _ [] w = w
putAll h (c : cs) w = case put h c w of !w' -> putAll h cs w'

-- | GHC fills a buffer with a string before it writes it, so a string that
-- throws writes nothing.
evaluated :: String -> ()
evaluated [] = ()
evaluated (!_ : cs) = evaluated cs

-- | The function has the same name in GHC; the third argument says whether a
-- newline follows.
hPutStr' :: Word# -> String -> Bool -> World -> (World, ())
hPutStr' h s nl w = case evaluated s of
  () -> case putAll h s w of
    !w1 -> if nl then case put h '\n' w1 of !w2 -> (w2, ()) else (w1, ())

hPutChar :: Word# -> Char -> World -> (World, ())
hPutChar h c w = case put h c w of !w' -> (w', ())

hFlush :: Word# -> World -> (World, ())
hFlush _ w = (w, ())

hSetBuffering :: Word# -> mode -> World -> (World, ())
hSetBuffering _ !_ w = (w, ())
